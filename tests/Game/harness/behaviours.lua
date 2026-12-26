-- tests/Game/harness/behaviours.lua (harness design §3.1, layer 2): seeded behaviours that drive entities over time,
-- few and parametric: `melee` (white swings per hand, presses, a queued strike, an on-swing proc, a DoT), `caster`
-- (cast bars, spell schools, an optional pet: a `melee` of its own), `mob` (swings at its target, a spell). The matrix
-- comes from parameters and seeds. Named by shape only (boundary rule).
local M = {}

-- Our white swings' outcome rates (P log 2: 10 MISS, 3 DODGE, 3 PARRY in 71 swings; 8 crits in 69 wounds).
M.RATES = { miss = 0.14, dodge = 0.04, parry = 0.04, glancing = 0, crit = 0.12 }
-- A mob's swings at a player: the player's avoid table is the victim's (`entity.avoid`); this is the mob's crit.
M.MOB_CRIT = 0.05
local SAME_MS = { "MISS", "DODGE", "PARRY" }

--- Parry haste (parry-haste spec decision 57; wowsims's attack.go applyParryHaste, the owner's ruling 2026-10-23):
--- the pull of a parrier's main-hand swing due in `r` s of duration `d`. The world's own copy of the belief's
--- L.ParryPull (world_spec pins them equal): the truth runs no addon code.
function M.parryPull(r, d)
    if d <= 0 or r <= 0.2 * d then
        return 0
    end
    return math.min(0.4 * d, r - 0.2 * d)
end

-- One outcome from `rates` (miss, dodge, parry, block, glancing, crit, crushing): the action and its flag. A mob's crush
-- comes last, after its crit (wowsims spell_outcome.go:519-525).
local function roll(r, rates)
    local x = r.next()
    for _, k in ipairs({ "miss", "dodge", "parry", "block" }) do
        local p = rates[k] or 0
        if x < p then
            return k:upper(), ""
        end
        x = x - p
    end
    if x < (rates.glancing or 0) then
        return "WOUND", "GLANCING"
    end
    x = x - (rates.glancing or 0)
    if x < (rates.crit or 0) then
        return "WOUND", "CRITICAL"
    end
    x = x - (rates.crit or 0)
    if x < (rates.crushing or 0) then
        return "WOUND", "CRUSHING"
    end
    return "WOUND", ""
end
M.roll = roll

-- A white hit's amount: the weapon's roll x the attacker's damage multiplier, less the victim's armour, doubled for a
-- crit, half more for a crush (spell_outcome.go:785-802); a glancing blow is `glance` ({ lo, hi } absolute) or three quarters.
local function amount(r, w, e, victim, flag, glance)
    local a = r.int(w[1], w[2]) * e.dmgMult * (1 - (victim and victim.dr or 0))
    if flag == "CRITICAL" then
        a = a * 2
    elseif flag == "CRUSHING" then
        a = a * 1.5
    elseif flag == "GLANCING" then
        a = glance and r.int(glance[1], glance[2]) or a * 0.75
    end
    return math.max(1, math.floor(a + 0.5))
end

--- A melee player: per weapon hand, a swing every speed / haste from a random phase, its outcome rolled from `p.rates`
--- (default RATES). `p.land(W, e, hand, t, period)`: ours only, the lag before the outcome lands (observer.lua); without it the
--- outcome is at the swing (another player's). `p.rage` { main, off } or fn(hand, amount, flag): what a landed swing
--- of ours pays, at the swing (R1); `p.critRage` { main, off }: the extra a CRITICAL one pays; `p.payIn`: the form whose landed swings pay
--- (nil: every form). A queued strike (W.queueStrike) our power no longer covers at the swing is dropped (a white swing).
--- `p.presses` { { t, spell, cost, kind } }: kind "queue" (the next main-hand swing is a strike of `p.strike`
--- { lo, hi }), "dot" (`p.dot` { every, n, amount } ticks, school 1), "cast" (no outcome); each only if our power
--- covers its cost.
--- `p.strikes`: another player's chance per main-hand swing to make it a strike frame (G: WOUND 0 + damage).
--- `p.proc` { chance, amount }: a school-32 wound on the swing event (1-2 ms after it). `p.glance` { lo, hi }.
--- `p.sameMs`: the chance per swing of ours of an unexplained avoid in its ms (`ev.sameMs`, the observer's knob);
--- our strike frames carry their order (`ev.order`). Both come from `W.crng`; every draw is the behaviour's.
function M.melee(p)
    p = p or {}
    return function(W, e)
        local rates = p.rates or M.RATES
        e.lastSwing, e.landAt = { 0, 0 }, { 0, 0 }
        e.swingAt, e.swingGen = { 0, 0 }, { 0, 0 } -- per hand: the pending swing's due time, its schedule's generation
        e.restartSwing = {} -- per hand: a cast of ours that restarts the swing (W.press, wowsims EV-0334) calls it
        for h = 1, #e.weapons do
            local swing
            -- (re)schedules this hand's swing at t; an earlier schedule goes stale (parry haste moves it)
            local function due(t)
                local g = e.swingGen[h] + 1
                e.swingGen[h], e.swingAt[h] = g, t
                W.at(t, function()
                    if e.swingGen[h] == g then
                        swing()
                    end
                end)
            end
            e.restartSwing[h] = function() -- a whole main-hand swing, half an off-hand one
                if not e.stopped then
                    due(W.t + e.weapons[h][3] / (p.haste or 1) * (h == 1 and 1 or 0.5))
                end
            end
            if h == 1 then -- parry haste (decision 63): our parry pulls the main hand's pending swing
                e.hasten = function()
                    local x = M.parryPull(e.swingAt[1] - W.t, e.weapons[1][3] / (p.haste or 1))
                    if x > 0 and not e.stopped then
                        due(e.swingAt[1] - x)
                    end
                end
            end
            function swing() -- the local above
                local tgt = e.target
                local w = e.weapons[h]
                if e.swingHeld then -- a cast that restarts the swing holds one due under it (attack.go) until its end
                    return
                end
                if e.stopped or not tgt or tgt.health <= 0 then
                    -- a multi-life world moves our target on 0.5 s after a kill (world.lua): a swing due in that gap
                    -- keeps the timer, as out of reach below, instead of ending our auto attack for the fight
                    if not e.stopped and W.livesLeft and W.livesLeft > 0 then
                        due(W.t + w[3] / (p.haste or 1))
                    end
                    return
                end
                -- shortcut: out of reach only for us (the world's one position); the timer runs on, not reset at reach
                if e == W.ents[1] and not W.inMelee() then
                    due(W.t + w[3] / (p.haste or 1))
                    return
                end
                local foreign = h == 1 and p.strikes and W.rng.chance(p.strikes)
                if h == 1 and e.queued and e.queued.price then -- priced at its swing (W.queueStrike)
                    e.queued.cost = e.queued.price(W, e)
                end
                if h == 1 and e.queued and e.power < (e.queued.cost or 0) then -- short at the swing: a white one
                    W.emit({ kind = "unqueue", src = e, spell = e.queued.spell, ids = e.queued.ids })
                    e.queued = nil
                end
                if h == 1 and (e.queued or foreign) then
                    local q = e.queued or {}
                    e.queued = nil
                    if (q.cd or 0) > 0 then -- a queued strike's cooldown starts at its swing
                        e.cdUntil[q.key] = W.t + q.cd
                    end
                    -- our strike frame's order (P log 1's, then the brief's): 1 the success first, 2 the swing first
                    local order = p.land and (W.crng.chance(0.5) and 1 or 2) or nil
                    -- our strike rolls its press's avoids (W.hit's sets: "melee" by default); a foreign one lands.
                    -- Its crit shows only for a press that declares `crits` (the other worlds' strikes stay as they were)
                    local act, flag = "WOUND", ""
                    if q.spell then
                        act, flag = W.rollOutcome(tgt, q.outcomes)
                        flag = q.crits and flag or ""
                    end
                    local hit = W.rng.int((q.amount or p.strike or w)[1], (q.amount or p.strike or w)[2])
                    hit = flag == "CRITICAL" and hit * 2 or hit
                    if act ~= "WOUND" then
                        e.avoidAt[act] = W.t
                    end
                    W.emit({
                        kind = "strike",
                        src = e,
                        dst = tgt,
                        hand = 1,
                        act = act,
                        flag = flag,
                        amount = act == "WOUND" and hit or 0,
                        school = 1,
                        spell = q.spell,
                        ids = q.ids,
                        cost = q.cost,
                        cd = q.cd,
                        speed = w[3],
                        order = order,
                    })
                    if act ~= "WOUND" and (q.refund or 0) > 0 and (q.cost or 0) > 0 then -- its press's refund (W.hit), after the strike frame's spend
                        W.emit({ kind = "gain", src = e, pt = q.pt, rage = q.refund * q.cost, refund = true })
                    end
                    if q.spell and e.struck then -- our content sees its strike's outcome (a crit's proc)
                        e.struck(W, act, flag)
                    end
                else
                    local act, flag = roll(W.rng, rates)
                    local amt = act == "WOUND" and amount(W.rng, w, e, tgt, flag, p.glance) or 0
                    -- an unexplained avoid on the target in our swing event's ms (P log 2), rolled here from the
                    -- client-detail generator so the observer draws nothing (a press changes the fight's future,
                    -- never how its past is observed) and W.rng's draws per seed stay as they were
                    local same = p.sameMs and W.crng.chance(p.sameMs) and W.crng.pick(SAME_MS) or nil
                    -- what a landed swing of ours pays, at the swing: rage is gained on the swing, not on its combat
                    -- log entry (checkpoint R1, measured by the user 2026-10-20); its outcome lands a lag later
                    local rage = nil
                    if p.land and act == "WOUND" then
                        rage = p.rage
                        if type(rage) == "function" then
                            rage = rage(h, amt, flag)
                        else
                            rage = rage and rage[h] or nil
                        end
                        if flag == "CRITICAL" and p.critRage then
                            rage = (rage or 0) + (p.critRage[h] or 0)
                        end
                        if p.payIn and e.form ~= p.payIn then
                            rage = nil
                        end
                    end
                    local sw = W.emit({
                        kind = "swing",
                        src = e,
                        dst = tgt,
                        hand = h,
                        act = act,
                        flag = flag,
                        amount = amt,
                        school = 1,
                        speed = w[3] / (p.haste or 1), -- the client's hasted duration
                        ours = p.land ~= nil,
                        sameMs = same,
                        rage = rage,
                    })
                    if p.splash and not p.land then -- another player's splash: the same hit on a second mob
                        for _, m in ipairs(W.ents) do
                            if m.kind == "mob" and m ~= tgt and not m.dead then
                                W.emit({
                                    kind = "swing",
                                    src = e,
                                    dst = m,
                                    hand = h,
                                    act = act,
                                    flag = flag,
                                    amount = amt,
                                    school = 1,
                                    speed = w[3],
                                })
                                break
                            end
                        end
                    end
                    if p.land then
                        local lag = p.land(W, e, h, W.t, w[3] / (p.haste or 1))
                        e.landAt[h] = W.t + lag
                        W.at(W.t + lag, function()
                            if act ~= "WOUND" then
                                e.avoidAt[act] = W.t -- the world's truth a content requirement reads (an opening)
                            end
                            W.emit({
                                kind = "land",
                                src = e,
                                dst = tgt,
                                hand = h,
                                act = act,
                                flag = flag,
                                amount = amt,
                                school = 1,
                                swing = sw,
                            })
                            if e.landed then -- our content sees the outcome land (an aura the next hit spends)
                                e.landed(W, act, h)
                            end
                        end)
                    end
                    if p.proc and W.rng.chance(p.proc[1]) then
                        W.at(W.t + W.rng.int(1, 2) / 1000, function()
                            local proc =
                                { kind = "proc", src = e, dst = tgt, act = "WOUND", amount = p.proc[2], school = 32 }
                            W.emit(proc)
                        end)
                    end
                end
                e.lastSwing[h] = W.t
                due(W.t + w[3] / (p.haste or 1))
            end
            if not p.noSwing then
                due(W.t + (p.phase and p.phase[h] or W.rng.next() * e.weapons[h][3]))
            end
        end
        for _, press in ipairs(p.presses or {}) do
            W.at(press[1], function()
                if e.stopped or e.power < press[3] then
                    return
                end
                if press[4] == "queue" then
                    e.queued = { spell = press[2], cost = press[3] }
                    return
                end
                W.emit({ kind = "cast", src = e, dst = e.target, spell = press[2], cost = press[3] })
                if press[4] == "dot" then
                    for k = 1, p.dot[2] do
                        W.at(W.t + k * p.dot[1], function()
                            W.emit({
                                kind = "tick",
                                src = e,
                                dst = e.target,
                                act = "WOUND",
                                amount = p.dot[3],
                                school = 1,
                            })
                        end)
                    end
                end
            end)
        end
    end
end

--- Our scripted spells (the detection suite, unit-registry spec §6.2), as the fake spec's expect abilities:
--- `p.spells` { { t, kind } }: "instant" (fire 30-40 at once), "bolt" (a 1.5 s cast of nature 14-18 landing
--- `p.distance` / 20 s after its success), "doti" (arcane 8-9 at once, then 4 ticks of 4 every 3 s), "ticks" (5 ticks of
--- 6 every 3 s after a `p.distance` / 40 s flight; its miss arrives then), "none", "bogus" (an instant on its
--- default type), "unmapped" (a success no ability maps), "refused" (SENT then FAILED: no success), "aoe" (an
--- instant on our target and every other mob with a plate), "chan" (a 3 s channel ticking arcane 5 every 1 s).
--- `p.distance` yards [20]; `p.jitter` the cast events' extra latency bound [0] (W.crng, on the truth).
function M.ours(p)
    local KEYS = {
        instant = { "spender_f", "INSTANT" },
        bolt = { "spender_p", "BOLT" },
        doti = { "spender_m", "DOTI" },
        ticks = { "spender_s", "TICKS" },
        none = { "spender_n", "NONE" },
        bogus = { "spender_q", "BOGUS" },
        aoe = { "spender_f", "INSTANT" },
        chan = { "spender_h", "CHAN" },
    }
    return function(W, e)
        local d = p.distance or 20
        local function effect(kind, pinned)
            return function(W2, me)
                local tgt, t0 = pinned or me.target, W2.t
                if not tgt then
                    return
                end
                if kind == "instant" or kind == "bogus" then
                    W2.hit(me, tgt, W2.rng.int(30, 40), 4, "spell", t0)
                elseif kind == "aoe" then
                    for _, m in ipairs(W2.ents) do
                        if m.kind == "mob" and not m.dead and (m == tgt or m.plate) then
                            W2.hit(me, m, W2.rng.int(30, 40), 4, "spell", t0)
                        end
                    end
                elseif kind == "bolt" then
                    W2.hitAt(me, tgt, W2.rng.int(14, 18), 8, "spell", d / 20, t0)
                elseif kind == "doti" then
                    local ev = W2.hit(me, tgt, W2.rng.int(8, 9), 64, "spell", t0)
                    if ev.act == "WOUND" then
                        W2.dot(me, tgt, 3, 4, 4, 64, "doti", t0)
                    end
                elseif kind == "ticks" then
                    W2.at(t0 + d / 40, function()
                        local act = W2.rollOutcome(tgt, "spell")
                        if act ~= "WOUND" then
                            W2.emit({
                                kind = "spell",
                                src = me,
                                dst = tgt,
                                act = act,
                                flag = "",
                                amount = 0,
                                school = 1,
                                castT = t0,
                            })
                        else
                            W2.dot(me, tgt, 3, 5, 6, 8, "ticks", t0)
                        end
                    end)
                end
            end
        end
        for _, sp in ipairs(p.spells or {}) do
            W.at(sp[1], function()
                local kind = sp[2]
                if e.stopped then
                    return
                elseif kind == "unmapped" then
                    W.emit({ kind = "cast", src = e, dst = e.target, spell = "POTION" })
                    return
                elseif kind == "refused" then
                    W.emit({ kind = "refused", src = e, spell = "BOLT" })
                    return
                end
                local key = KEYS[kind]
                -- the target at the press: a hard cast lands on it after a swap mid-cast (K5's SENT pin)
                local press = { spell = key[2], gcd = 1.5, effect = effect(kind, e.target) }
                if kind == "bolt" then
                    press.cast = 1.5
                elseif kind == "chan" then
                    press.channel = {
                        length = 3,
                        tick = 1,
                        effect = function(W2, me)
                            if me.target then
                                W2.hit(me, me.target, 5, 64, "spell", W2.t)
                            end
                        end,
                    }
                    press.effect = nil
                end
                local n0 = #W.truth
                W.press(e, key[1], press)
                if p.jitter then -- on the success (after its outcome, or a hard cast's end): the press's own cast
                    W.at(W.t + (press.cast or 0), function()
                        for i = n0 + 1, #W.truth do
                            local ev = W.truth[i]
                            if ev.kind == "cast" and ev.src == e then
                                ev.jitter = W.crng.next() * p.jitter
                                return
                            end
                        end
                    end)
                end
            end)
        end
    end
end

--- A caster: a spell every `p.every` s (a `p.cast` s bar first), school `p.school` (2, 4, 8 or 32), amount `p.amount`
--- { lo, hi }, resisted (MISS) at `p.resist`; its casts are another player's (secret IDs). `p.pet`: a melee behaviour
--- for a pet entity `p.petEntity` on the caster's target.
function M.caster(p)
    return function(W, e)
        local function cast()
            if e.stopped or not e.target or e.target.health <= 0 then
                return
            end
            W.emit({ kind = "cast", src = e, dst = e.target, spell = "SECRET" })
            local resisted = W.rng.chance(p.resist or 0)
            W.emit({
                kind = "spell",
                src = e,
                dst = e.target,
                act = resisted and "MISS" or "WOUND",
                flag = "",
                amount = resisted and 0 or W.rng.int(p.amount[1], p.amount[2]),
                school = p.school or 8,
            })
            W.at(W.t + p.every * (0.8 + 0.4 * W.rng.next()), cast)
        end
        W.at(W.t + (p.cast or 1.5) + W.rng.next(), cast)
    end
end

--- A mob: a swing at its target every weapon speed, rolled against the target's `avoid` table and `p.crit`; `p.spell`
--- { every, lo, hi, school }: a spell at its target.
function M.mob(p)
    p = p or {}
    return function(W, e)
        local swing
        local gen, at = 0, 0
        local function due(t) -- (re)schedules the swing at t; an earlier schedule goes stale (parry haste moves it)
            gen, at = gen + 1, t
            local g = gen
            W.at(t, function()
                if gen == g then
                    swing()
                end
            end)
        end
        -- parry haste (decision 63): this mob's parry pulls its pending swing while it attacks
        e.hasten = function()
            local x = M.parryPull(at - W.t, e.weapons[1][3])
            if x > 0 and e.target and not e.stopped then
                due(at - x)
            end
        end
        function swing() -- the local above
            local v = e.target
            if e.stopped or e.health <= 0 then
                return
            elseif not v then -- not attacking anyone yet (a later `targetSwitch`): look again a swing later
                due(W.t + e.weapons[1][3])
                return
            end
            local rates = { miss = v.avoid.miss, dodge = v.avoid.dodge, parry = v.avoid.parry, block = v.avoid.block }
            rates.crit = p.crit or M.MOB_CRIT
            if v.taking then -- the victim's content: its auras change this swing's rates (a block chance up)
                v.taking(W, e, rates)
            end
            local act, flag = roll(W.rng, rates)
            local amt = act == "WOUND" and amount(W.rng, e.weapons[1], e, v, flag) or 0
            local blocked
            if act == "BLOCK" and v.partialBlock then -- (opt-in) wowsims's block takes the victim's block value off a hit over it
                -- (spell_outcome.go:749-775): the client's WOUND flagged BLOCK_REDUCED, `blocked` what it took
                amt = amount(W.rng, e.weapons[1], e, v, "")
                blocked = v.stats and v.stats.block or 0
                if amt <= blocked then -- a hit at or under the value is blocked in full (spell_result.go:142-144): a BLOCK row
                    -- of amount 0, no damage rage, Shield Specialization still pays
                    blocked, flag, amt = nil, "", 0
                else
                    act, flag, amt = "WOUND", "BLOCK_REDUCED", amt - blocked
                end
            end
            W.emit({
                kind = "swing",
                src = e,
                dst = v,
                hand = 1,
                act = act,
                flag = flag,
                amount = amt,
                blocked = blocked,
                school = 1,
            })
            if v.took then -- the victim's content sees the outcome (a charge a block spends)
                v.took(W, e, act, flag)
            end
            due(W.t + e.weapons[1][3])
        end
        due(W.t + (p.phase or W.rng.next() * e.weapons[1][3]))
        if p.spell then
            local s = p.spell
            local function spell()
                if e.stopped or e.health <= 0 or not e.target then
                    return
                end
                local amt = W.rng.int(s[2], s[3])
                W.emit({
                    kind = "spell",
                    src = e,
                    dst = e.target,
                    act = "WOUND",
                    flag = "",
                    amount = amt,
                    school = s[4],
                })
                W.at(W.t + s[1], spell)
            end
            W.at(W.t + s[1] * W.rng.next() + 1, spell)
        end
    end
end

return M
