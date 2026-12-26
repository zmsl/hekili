-- tests/Game/harness/observer.lua (harness design §3.1, layer 4): turns the world's true stream into what the client
-- shows OUR character, as flat arrays the drive loop fires through fake_api. The only place that encodes the client;
-- every rule names its log (P = docs/research/2026-10-16-swing-outcome-pairing.md, G = the group captures doc, U = the
-- UNIT_COMBAT research), and a rule without one is UNMEASURED with a knob in DEFAULTS.
local fs = require("Game.State.helpers.fake_spec")
local fake = require("Game.State.helpers.fake_api")

local M = {}

M.DEFAULTS = {
    -- Our landing lag after PLAYER_SWING (P log 2, G5): main N(474 ms, 40 ms), a share in a uniform tail over 0.1-1.3 s
    -- (log 2: 5 of 36 outside 435-552 ms; G5: 5 of 22 outside 436-556 ms).
    main = { med = 0.474, sd = 0.04, tail = 0.15 },
    -- Off hand (G5 ruling): 0.703 s after its own swing, or 1.686 s after the latest main swing at or before it, or in
    -- the main hit's frame, else the tail. The shares sit within 0.15 of both logs' (log 2: 10 and 21 of 33; G5: 12 and
    -- 7 of 20, one in the main frame), which only their midpoint does.
    off = { own = 0.703, ownSd = 0.006, main = 1.686, mainSd = 0.004, pOwn = 0.452, pMain = 0.49, pFrame = 0.03 },
    tail = { 0.1, 1.3 },
    sameMs = 3 / 87, -- an avoid on the target in the same ms as our swing event, per swing (P log 2: 3 of 87); the
    -- behaviour rolls it (scenarios.lua passes this knob), the observer fires what it rolled
    usable = false, -- answer usability (true: the fake spec's COSTS against our power; a list: the content's); off: no pins
    usableDelay = 0.1, -- SPELL_UPDATE_USABLE after a true gain that flips an answer (UNMEASURED until G7); a spend at once
    targetTokens = { "plate", "target" }, -- "plate": the target's nameplateN (P logs 1-2: nameplate1 then target)
    plainSpeed = false, -- UnitAttackSpeed of a hostile plain (Attackers.lua notes: secret on Forever)
    secretUnitIs = false, -- UnitIsUnit("<plate>target", "player") answers secret (spec §3.1: plain or secret, UNMEASURED)
    notTargeted = false, -- UnitIsUnit("targettarget", "player") answers false even while our target targets us (replay.lua)
    -- A secret-free client (the headless loop's oracle, design §4/D4): our power (`powerType`, its event token
    -- `powerToken`), the target's health and our cooldown times plain, the target's auras listed (no auraError). The
    -- events are the same; usability without delay is the caller's `usableDelay = 0`.
    plain = false,
    gcdSpell = nil, -- the spell whose cooldown is the GCD (the addon's constant; nil: no GCD answers)
    powerType = 1,
    powerToken = "RAGE",
    -- Power reads by type: { [powerType] = "always" | "ooc" | "never" } (UnitPower plain always, out of combat only, or
    -- never: the swing-paid type's default, as measured in combat); "always" and "ooc" answer each change with
    -- UNIT_POWER_FREQUENT and the type's token in `powerTokens` ({ [powerType] = token }; default `powerToken`).
    plainPower = false,
    powerTokens = false,
    powerMax = false, -- UnitPowerMax answers the world's pools at the out-of-combat reads (the replay's: the log's)
    regenRead = true, -- GetPowerRegenForPowerType answers the true rate out of combat (probe W), secret in combat
    playerSpeed = false, -- UnitAttackSpeed("player") answers our weapons' periods with the damage cache (out of combat)
    forms = false, -- the client's forms (index to spell ID: the content's), answered once
    -- 2026-10-22 captures (unit-registry spec §6.1): Action Targeting off by default (softenemy then never fires);
    -- the DELAYED pushback row is opt-in (it moves the player's UNIT_COMBAT 0.37 s later).
    actionTargeting = false,
    pushback = false,
    enterCombat = false, -- PLAYER_ENTER_COMBAT at the pull (K10: the first swing's mark, Task 9's T.first)
    firstLag = nil, -- the first main-hand swing's landing lag (K10; probe U10's one sample: 989 ms)
    -- A kill's shape by kind (s, from the kill truth; spec §2.5): the death events after the blow; a white swing's
    -- clear after its swing (its row comes at the landing lag, on the corpse); a projectile's clear after the death and
    -- its row after the clear (11-36 ms measured); an instant's clear after its row.
    -- A white-swing kill (the kill-events capture): PARTY_KILL at the swing, the death +2 ms, the target none +4 ms; the
    -- 100 ms clear is an instant strike's, after its row (Rogue capture b).
    killTiming = { died = 0.002, meleeClear = 0.004, flightClear = 0.002, flightRow = 0.020, strikeClear = 0.100 },
    killTokens = { melee = { "softinteract" }, flight = { "plate", "target", "softinteract" } },
    -- A secret-free client's target health after our white swing: at the swing (true, the measured model's default)
    -- or at its landing row (false). UNMEASURED: probe U12 (does the execute usability flag flip at the swing or at
    -- the row). shortcut: the usability answers (k.usable) read the world's true health at the swing either way;
    -- upgrade them to the client's view if U12 measures the row.
    healthAtSwing = true,
    -- The providers' measured shapes (providers spec §4.2), events only, from W.mrng: `meter` the damage meter's
    -- DAMAGE_METER_COMBAT_SESSION_UPDATED groups (DM research §2: a hit swing of the group 0-11 ms after it, none for an
    -- avoid; spells and procs in their row's frame, ticks 1-2 ms; type 7 at a hit on the group), `viewer` the Cooldown
    -- Manager's item edges 3-5 ms after an aura of ours (CV research §2), `takenLag` moves the hit row on us by it
    -- +-0.09 s (s; type 7 leads it by 0.39-0.57 s in game: 0.48 is the measured shape; it moves rows, so no floor run
    -- turns it on), `group` false: the other sources are strangers (their hits never tick).
    meter = false,
    viewer = false,
    takenLag = 0,
    group = true,
    -- Live (owner's /vslog dump 2026-11-08): UNIT_COMBAT's amount (slot 4) is secret, its action, flag and school
    -- plain; the October beta's rows were all plain. On: the stream says so (`s.secretAmount`) and the drive fires
    -- every UNIT_COMBAT amount as fake_api's SECRET; a4 keeps the truth for the metrics. Never on the plain oracle.
    secretAmount = false,
    -- Live (FR-1, 2026-11-05): our own auras raise in combat (GetAuraDataByIndex("player")), so only the Cooldown
    -- Manager shows them. On (the live-auras arms, aura audit C1): "@auraError player" from the pull to combat's end,
    -- as the target's. Off by default: the gates' streams list our auras plain. Never on the plain oracle.
    secretPlayerAuras = false,
    -- (L972, the viewer-rebuild arm) our presses' avoid rows on others reach no ticket of the cast, as live's opener
    -- does (its row goes to the first swing's tie and the secret hit row never hands it back): no undo, so only the
    -- Cooldown Manager's verdict can close the missed debuff. Never on the plain oracle.
    lostAvoid = false,
    -- (LibHiddenValues lane B1, the bands arms) the hidden-value library's firings for fake_lhv.lua (drive.op `@lhv`):
    -- the true target health at each wound or heal on it and at each retarget (`@lhvPrime` first), our health at each
    -- wound or heal on us (world.lua's snapshot after it), each power at each change, all at the pre-pull. Added events
    -- only, never on the plain oracle.
    bands = false,
    -- (the ttd arm, with bands) each mob's plate health for the library's nameplate watches (fake_lhv.lua `plates`)
    plateBands = false,
    -- (mobHealths worlds, lane x5) a dead mob's plate answers UnitIsDead plainly true, so the count drops it
    platesDie = false,
    -- (integration design 5.4, lane B4; both UNMEASURED: study 3.1, whether the bars' displayed power leads what the
    -- server honours; only with `bands`) `bandLead` +1 / -1: the shown power is the true pool ahead of or behind by its
    -- latest regen tick (a predicted display, or one a server tick late; at full it shows full). `spendFirst` s: above
    -- 0 the cast event arrives that long after the bars show its spend (the power update ahead of the cast's success);
    -- below 0 the bars show a spend that long after its cast event (a display catching up with the cast). `gainFirst` s:
    -- the success of a cast that gains in its own frame (M.gains) arrives that long after the bars show the gain
    -- (review I4, re-review H2).
    bandLead = 0,
    spendFirst = 0,
    gainFirst = 0,
    -- (lane B4) false: the bars show no power (the watches prime for good), the bands-health arm: what the health bands
    -- alone change, which the B2 and B3 loop rows pin.
    bandPower = true,
    -- (lane aura-stacks, the aura-bands arm; only with `bands`) our auras' true stacks at each change on us, for
    -- fake_lhv.lua's aura kind (the Cooldown Manager's count text). Added events only.
    auraBands = false,
}

M.COMBAT_END = 1.0 -- s from a kill to PLAYER_REGEN_ENABLED when no attacker is left (Rogue kill-events capture)
M.PUSHBACK = 0.5 -- s a hit on us adds to our hard cast's bar (DELAYED's moved @casting; UNMEASURED)
M.FRAME = 1e-4 -- seconds: one update's events (a replay's lines of one timestamp sit 1e-6 apart; a strike's 1 ms is the next)

local SHOWN = { [0] = true, [1] = true, [3] = true } -- mana, rage, energy: the powers the bars show
-- the truth rows a cast of ours makes in its own frame (W.press's land and effects): under castJitter they wait for
-- its heard success; our swings, landings, ticks and other casts there are not its own. Shortcuts (review M1, M2, M6):
-- `aura` and `form` rows carry no src, so every aura row in the frame waits (a mob's debuff on us, a natural expiry too:
-- at most castJitter); only rows at the truth frame wait (a result the world schedules later is heard on time); our
-- ranged auto shots are cast rows and open a hold like any cast. Split by src / delay if a lag arm's numbers hinge on it.
M.RESULT = {
    totem = true,
    item = true,
    pet = true,
    petPower = true,
    stealthed = true,
    aura = true,
    form = true,
    gain = true,
    combo = true,
    spell = true,
    proc = true,
    cooldown = true,
    cdreset = true,
}

--- Whether truth row i, a cast of `us`, gains a shown power in its own frame (the rows after it) other than its refund:
--- what the bars can show ahead of its success.
function M.gains(truth, i, us)
    for j = i + 1, #truth do
        local x = truth[j]
        if x.t > truth[i].t then
            return false
        elseif x.src == us and x.kind == "gain" and not x.refund and (x.rage or 0) > 0 and SHOWN[x.pt or us.pt] then
            return true
        end
    end
    return false
end

--- Whether knobs k put truth row i (a cast or strike of `us`) and what the bars show of it at two times: a spend
--- (spendFirst, either way) or a gain (gainFirst). The order arms' extra cycle falls between the two (loop.midPolls).
function M.delays(k, us, truth, i)
    local ev = truth[i]
    if ev.src ~= us or (ev.kind ~= "cast" and ev.kind ~= "strike") then
        return false
    elseif k.spendFirst ~= 0 and (ev.cost or 0) > 0 then
        return true
    end
    return k.gainFirst > 0 and ev.kind == "cast" and M.gains(truth, i, us)
end

-- Our spells as the fake spec's (its costs: the usability answers).
M.SPELLS = {
    STRIKE = fs.SPENDER_B,
    DOT = fs.SPENDER_C,
    CAST = fs.SPENDER_A,
    OTHER = 1,
    INSTANT = fs.SPENDER_F,
    BOLT = fs.SPENDER_P,
    DOTI = fs.SPENDER_M,
    TICKS = fs.SPENDER_S,
    NONE = fs.SPENDER_N,
    BOGUS = fs.SPENDER_Q,
    CHAN = fs.SPENDER_H,
    POTION = 999999, -- no ability's: an unmapped success
}
M.COSTS = { { fs.SPENDER_A, 10 }, { fs.SPENDER_B, 15 }, { fs.SPENDER_C, 10 } }

--- Our landing lag (the `land` of behaviours.melee) under knobs `k`: the time from a swing of `hand` at `t` to its
--- outcome; an off-hand lag at or past `period` (the hand's hasted swing time) is its own-swing lag instead.
function M.lag(k)
    k = k or M.DEFAULTS
    local firstDone = false
    return function(W, e, hand, t, period)
        local r = W.rng
        if hand == 1 and k.firstLag and not firstDone then
            firstDone = true
            return k.firstLag -- U10: the first swing of a combat (one sample: 989 ms)
        end
        local function tail()
            return k.tail[1] + r.next() * (k.tail[2] - k.tail[1])
        end
        local o = k.off
        if hand == 1 then
            if r.chance(k.main.tail) then
                return tail()
            end
            return math.max(0.05, r.normal(k.main.med, k.main.sd))
        end
        local own = math.max(0.05, r.normal(o.own, o.ownSd))
        local x, d = r.next(), nil
        if x < o.pOwn then
            d = own
        elseif x < o.pOwn + o.pMain then
            d = e.lastSwing[1] + r.normal(o.main, o.mainSd) - t
            d = (e.lastSwing[1] > 0 and d > 0.05) and d or own
        elseif x < o.pOwn + o.pMain + o.pFrame then
            d = e.landAt[1] - t
            d = d > 0 and d or own
        else
            d = tail()
        end
        -- (L2263) both captures' off hand (2.5 s) landed every row before its next swing, as the belief's swing window
        -- assumes; past a faster hand's period no capture measured: the own lag, the same draws (no fresh one)
        -- shortcut: clamps the model to its measured support; upgrade from an in-game fast-off-hand capture
        return (period and d >= period) and own or d
    end
end

-- The token rank of a duplicate group (P logs 1-2, G, G5: nameplateN before target before softenemy/softinteract;
-- player before targettarget; partyN before nameplateN): the observer fires in this order, fixtures_spec checks it.
function M.rank(token)
    if token == "player" then
        return 1
    elseif token:match("^party") or token:match("^raid") then
        return 2
    elseif token:match("^nameplate") then
        return 3
    elseif token == "target" then
        return 4
    elseif token:match("^soft") then
        return 5
    end
    return 6 -- targettarget
end

--- An incremental observer of world `W` for our character (W.ents[1]) under knobs `k`. `obs.step(tEnd)` reads the truth
--- events at or before `tEnd` the world appended since the last step and appends to `obs.s` the client events at or
--- before `tEnd`, in time then sequence order (later ones, the usability delay or a strike's wound 1 ms on, wait for
--- a later step); it returns the first and last index it appended. The stream `obs.s`: { n, t[], ev[], a1..a5[], src[]
--- (1 ours, 2 another source, 3 unexplained, 0 not an outcome), hand[] (our swing's hand; 0 a cast's), swingT[] (our
--- swing's true time), actor[] (the entity index of a hit on us) }. An `ev` starting with "@" is a client-answer change
--- for the drive (`@damage` UnitDamage, `@usable`, `@form`, `@guid`, `@unitIs`, `@speed`, `@combat`, `@auraError`,
--- `@current` IsCurrentSpell, `@aura` an aura list entry, `@itemCount` C_Item.GetItemCount, `@pet` the pet unit and
--- its power, `@petPower`, `@stats` UnitStat's values, `@stealthed` IsStealthed, `@dead`, `@cooldown`, `@itemCooldown`, `@power`, `@regen`, `@attackSpeed`,
--- `@rangedSpeed`, `@forms`, `@distance` the range checks' yards), or `@truth` our true power after an event. It draws nothing from `W.rng` (the behaviours roll every
--- random choice and record it on the truth event), so batch and incremental streams of one world are equal for
--- power-only answers (in batch, a list answer that reads `W` sees the finished world at every time).
--- `k.usable`: true (the fake spec's COSTS against our power) or a list { { spellID, fn(W, us, power, view) -> ok,
--- short } } (the content's): IsSpellUsable's two answers (usable; unusable for lack of power), `@usable` 1, 2 or 3
--- (unusable for another reason); `power` is the client's view of our swing-paid power and `view[pt]` of each other
--- type's (a gain `usableDelay` late, a spend at once). Each answer is evaluated at every power change and, stepping,
--- at each step's end (an aura or a target's health may flip it).
function M.new(W, k)
    k = k or M.DEFAULTS
    local us = W.ents[1]
    local idx, plate, party, mobs = {}, {}, {}, {}
    local nMob, nParty = 0, 0
    for i, e in ipairs(W.ents) do
        idx[e] = i
        if e.kind == "mob" then
            nMob = nMob + 1
            plate[e], mobs[nMob] = "nameplate" .. nMob, e
        elseif e.kind == "player" and i > 1 then
            nParty = nParty + 1
            party[e] = "party" .. nParty
        elseif e.kind == "pet" then
            party[e] = "partypet1"
        end
    end
    local s = { n = 0, t = {}, ev = {}, a1 = {}, a2 = {}, a3 = {}, a4 = {}, a5 = {} }
    s.src, s.hand, s.swingT, s.actor, s.castT = {}, {}, {}, {}, {}
    s.secretAmount = k.secretAmount and not k.plain or false
    local obs = { s = s }
    local list, seq = {}, 0
    local function push(t, ev, a1, a2, a3, a4, a5, src, hand, swingT, actor, castT)
        seq = seq + 1
        list[#list + 1] = { t, seq, ev, a1, a2, a3, a4, a5, src or 0, hand or 0, swingT or 0, actor or 0, castT or 0 }
    end
    local function spellID(name)
        return M.SPELLS[name] or name -- a real ID (the content's) passes as is
    end
    -- (providers spec §4.2) a damage group: types 0, 1, 10 for the session, then the same for session 0 (DM §1)
    local session = 200
    local function group(t)
        for _, sid in ipairs({ session, 0 }) do
            for _, ty in ipairs({ 0, 1, 10 }) do
                push(t, "DAMAGE_METER_COMBAT_SESSION_UPDATED", ty, sid)
            end
        end
    end
    local function inGroup(e)
        return e == us or (k.group and party[e] ~= nil)
    end
    -- The meter's events for truth event `ev` (k.meter): added events only, so the stream without them is today's.
    -- A row while a group is still pending (its time at or after the row's) joins that batch: same-frame rows share
    -- one group (DM §2: a proc 2 ms after its swing, in the swing's group); otherwise a new group `lo`-`hi` ms on.
    local pending = -1
    local function groupFor(t, lo, hi)
        if pending >= t then
            return
        end
        pending = t + W.mrng.int(lo, hi) / 1000
        group(pending)
    end
    local function meter(t, ev)
        if ev.act ~= "WOUND" then
            return
        end
        local kind = ev.kind
        if kind == "swing" and inGroup(ev.src) then -- ours or a partner's, any hand; an avoid never (DM §2)
            groupFor(t, 0, 11)
        elseif (kind == "spell" or kind == "proc" or kind == "strike") and inGroup(ev.src) then
            groupFor(t, 3, 14)
        elseif kind == "tick" and inGroup(ev.src) then
            groupFor(t, 1, 2)
        end
        if (kind == "swing" or kind == "spell") and ev.dst and inGroup(ev.dst) and not inGroup(ev.src) then
            push(t, "DAMAGE_METER_COMBAT_SESSION_UPDATED", 7, session) -- a hit on the group, at its truth time
        end
    end
    -- our hard cast's and channel's castGUID numbers (their start's, carried to the success and the stop), and the
    -- hard cast's spell
    local hardN, chanN, castSpell = 0, 0, nil
    -- player then targettarget (P log 1 1297); another player's on partyN (G).
    local function tokensOf(v, ev)
        local out = {}
        if v == us then
            out[1] = "player"
            if ev.onUs then
                out[2] = "targettarget"
            end
        elseif v == ev.ourTarget then
            for _, tok in ipairs(k.targetTokens) do
                out[#out + 1] = tok == "plate" and plate[v] or tok
            end
            if k.actionTargeting then
                out[#out + 1] = "softenemy"
            end
        elseif plate[v] then
            out[1] = plate[v]
        elseif party[v] then
            out[1] = party[v]
        end
        table.sort(out, function(a, b)
            return M.rank(a) < M.rank(b)
        end)
        return out
    end
    local castOpen, castFrom, castTo = false, 0, 0 -- our hard cast in progress and its bar (DELAYED, pushback)
    -- the latest time our cast events reached the client (a success late by the cast-event latency): the client hears
    -- our casts in order, so a later cast's events never come before it
    local castHeard = -math.huge
    -- One player cast event, echoed on targettarget (another castBarID) while our target targets us: every kind of
    -- them (captures b and c: SENT, START, SUCCEEDED, STOP, FAILED, INTERRUPTED, DELAYED).
    local cursor = 0 -- the truth rows read (obs.step)
    -- The success of our cast, after what the bars show of it: a spend (k.spendFirst > 0), a gain (k.gainFirst > 0).
    local doneFrom, doneAt = -math.huge, 0 -- the delayed success's frame and its time (rows of its frame follow it, see read)
    local function castDone(t, ev)
        if not k.bands then
            return t
        elseif ev.cost and k.spendFirst > 0 then
            doneFrom, doneAt = ev.t, t + k.spendFirst
            return t + k.spendFirst
        elseif k.gainFirst > 0 and ev.kind == "cast" and M.gains(W.truth, cursor, us) then
            doneFrom, doneAt = ev.t, t + k.gainFirst
            return t + k.gainFirst
        end
        return t
    end
    -- (castJitter, the viewer-lag arms; L2186) `holds.from` / `holds.at`: our latest late cast's truth frame and its
    -- heard success, whose results of ours wait for it (live: a cast's results never come before its success, memory
    -- forever-cp-event-timing); its entries the windows { truth, heard } in which no usability answer is given (the
    -- answers read the world, which has the results)
    local holds = { from = -math.huge, at = 0 }
    local function castEv(t, onUs, name, g, id, a4, a5)
        push(t, name, "player", g, id, a4, a5)
        if onUs then
            push(t, name, "targettarget", g, id, a4 and (a4 .. "-tt") or nil, a5 and (a5 .. "-tt") or nil)
        end
    end
    local function sent(t, onUs, g, id)
        push(t, "UNIT_SPELLCAST_SENT", "player", "Mob", g, id)
        if onUs then
            push(t, "UNIT_SPELLCAST_SENT", "targettarget", "Mob", g, id)
        end
    end
    -- The tokens and time of a killing outcome (killTiming, killTokens); nil: the usual ones (an instant's).
    local function killShape(t, ev)
        local sw = ev.swing
        local kt = k.killTiming
        local list
        if ev.kind == "land" and sw and sw.killing then
            list = k.killTokens.melee -- at the landing lag, after the clear: the corpse only
        elseif ev.killing and ev.flight then
            t, list = t + kt.died + kt.flightClear + kt.flightRow, k.killTokens.flight
        end
        if not list then
            return nil
        end
        local toks = {}
        for _, tok in ipairs(list) do
            toks[#toks + 1] = tok == "plate" and plate[ev.dst] or tok
        end
        return t, toks
    end
    local cleared = {} -- [mob] = the time our target's kill cleared it: the corpse answers softinteract from then
    local function outcome(t, ev, src, hand, swingT)
        local toks = tokensOf(ev.dst, ev)
        local kt, ktoks = killShape(t, ev)
        if kt then
            t, toks = kt, ktoks
        elseif cleared[ev.dst] and t >= cleared[ev.dst] then -- after the clear "target" names nobody: the corpse's
            -- rows come on softinteract alone (kill-events capture 4820; spec §2.2). For a non-killing post-clear row
            -- this is a choice stronger than the measurement: capture b's 74805 came on the plate and soft
            toks = { "softinteract" }
        end
        if ev.dst == us and castOpen and k.pushback and ev.act == "WOUND" then
            -- shortcut: the bar moves on the client only (the world's cast still ends at its press's end); move the
            -- world's too when a suite reads the success's time under pushback
            castTo = castTo + M.PUSHBACK
            push(t, "@casting", castFrom * 1000, castTo * 1000)
            castEv(t, ev.onUs, "UNIT_SPELLCAST_DELAYED", "Cast-" .. hardN, spellID(castSpell), "Bar-" .. hardN)
            t = t + 0.37 -- the player's row comes about 0.37 s after DELAYED (capture b)
        end
        for _, tok in ipairs(toks) do
            push(
                t,
                "UNIT_COMBAT",
                tok,
                ev.act,
                ev.flag or "",
                ev.amount or 0,
                ev.school or 1,
                src,
                hand,
                swingT,
                idx[ev.src],
                ev.castT
            )
        end
    end
    -- the viewer arms: our auras on each entity (aura -> expires), and the target the items last read (CDM Task 8)
    local mine, viewerTarget, retargetAt = {}, false, -math.huge
    local viewerLast = {} -- (unit .. aura) -> its last @viewer edge's time: the client takes them in order (review I1)
    -- (k.bands) each entity's health as the wounds and heals left it, and the target the hidden-value library reads
    -- from the prepull's snapshot (world.lua): e.health is the world's end, the observer reading a world already run
    local hp, bandTarget, start = {}, nil, {}
    local targetDied = false -- our target's death pushed `@dead target`: cleared at the next live target (x5 H-MT3)
    local tick, late = {}, {} -- (k.bandLead) each power's latest regen tick; (k.spendFirst < 0) spends not shown yet
    for _, ev in ipairs(W.truth) do
        if ev.kind == "prepull" then
            start = ev.hp or start
            break
        end
    end
    for _, e in ipairs(W.ents) do
        hp[e] = start[e] or e.health
    end
    -- (k.plateBands) a mob's plate in the hidden-value library: primed at its first ADDED (targets() repeats ADDED at
    -- each target event; the client fires it once a plate shows), then its health at each wound or heal, gone at its
    -- REMOVED and at its death (shortcut: the real plate's death shows at the plate's removal about 0.25 s later; the
    -- client's REMOVED there is not modelled, as before)
    local plateUp = {}
    local function plateBand(t, e)
        if k.plateBands and not plateUp[e] then
            plateUp[e] = true
            push(t, "@lhvPrime", plate[e])
            push(t, "@lhv", "health", plate[e], nil, hp[e], e.healthMax)
        end
    end
    local function plateGone(t, e)
        if plateUp[e] then
            plateUp[e] = nil
            push(t, "@lhv", "health", plate[e], nil, nil, nil)
        end
    end
    local function retarget(t, tgt) -- the client re-reads its target items the frame after a change (CDM-O: f=1)
        if k.bands and tgt ~= bandTarget then -- the library's target watches prime again on the new unit
            bandTarget = tgt
            push(t, "@lhvPrime", "target")
            push(t, "@lhv", "health", "target", nil, tgt and hp[tgt] or nil, tgt and tgt.healthMax or nil)
        end
        if k.viewer and tgt ~= viewerTarget then
            viewerTarget, retargetAt = tgt, t + 0.005
            push(retargetAt, "@viewerRetarget")
            local auras = {}
            for id, expires in pairs(tgt and mine[tgt] or {}) do
                if expires == 0 or expires > t then -- 0: no expiry
                    auras[#auras + 1] = id
                end
            end
            table.sort(auras) -- pairs order is not stable: the stream must be
            for _, id in ipairs(auras) do
                push(t + 0.005, "@viewer", "target", id, true, "player")
            end
        end
    end
    -- the "target" aura list follows our target (the client answers the new mob's auras): each mob's live aura events,
    -- and the mob the list holds now
    local onMob, auraTarget = {}, nil
    local function sortedIds(e)
        local ids = {}
        for id in pairs(e and onMob[e] or {}) do
            ids[#ids + 1] = id
        end
        table.sort(ids) -- pairs order is not stable: the stream must be
        return ids
    end
    local function relist(t, tgt)
        if tgt == auraTarget then
            return
        end
        for _, id in ipairs(sortedIds(auraTarget)) do
            push(t, "@aura", "target", id, 0, 0, 0)
        end
        auraTarget = tgt
        for _, id in ipairs(sortedIds(tgt)) do
            local a = onMob[tgt][id]
            push(t, "@aura", "target", id, a.stacks, a.expires, a.duration)
        end
    end
    -- (lane FMT, k.comboTarget) GetComboPoints("player", "target"): the pool on the mob holding it, 0 on any other
    local comboMob, comboTgt, comboRead = nil, nil, nil
    local function targets(t, ev)
        local tt = ev.targets
        for _, e in ipairs(mobs) do
            local tok = plate[e]
            push(t, "@guid", tok, e.guid)
            if k.secretUnitIs then
                push(t, "@unitIs", tok .. "target", fake.SECRET)
            else
                push(t, "@unitIs", tok .. "target", tt[e] == us and "player" or nil)
            end
            if k.plainSpeed then
                push(t, "@speed", tok, e.weapons[1][3])
            end
        end
        for _, e in ipairs(mobs) do
            push(t, "NAME_PLATE_UNIT_ADDED", plate[e])
            if (hp[e] or 0) > 0 then -- the observer reads a world already run: e.dead is its end
                plateBand(t, e)
            end
        end
        local tgt = tt[us] or nil
        push(t, "@guid", "target", tgt and tgt.guid)
        comboTgt = tgt
        comboRead(t)
        if targetDied and tgt and (hp[tgt] or 0) > 0 then -- (x5 H-MT3) a live new target: UnitIsDead("target") false
            targetDied = false
            push(t, "@dead", "target", nil)
        end
        if k.actionTargeting then
            push(t, "@guid", "softenemy", tgt and tgt.guid)
        end
        push(t, "@unitIs", "targettarget", not k.notTargeted and tgt and tt[tgt] == us and "player" or nil)
        if k.plainSpeed and tgt then
            push(t, "@speed", "target", tgt.weapons[1][3])
        end
        if ev.relist then -- shortcut: swapEvery's swaps only, so switchTo's default-arm streams stay as they were;
            -- set it on switchTo too when a switchTo world reads the target's auras after its switch
            relist(t, tgt or nil)
        end
        push(t, "PLAYER_TARGET_CHANGED")
        retarget(t, tgt)
    end
    -- UnitDamage read out of combat only (docs/superpowers/specs/2026-10-16-forever-protection-design.md §1.1); the
    -- attack speeds (Sources/Swing.lua, probe W PR2) and the regen rates (probe W: 10.001 a second out of combat) too.
    local maxSent = {} -- by power type: the maximum last pushed (cache)
    local function cache(t, ev)
        local d = ev.damage
        push(t, "@damage", d[1], d[2], d[3], d[4])
        if k.powerMax then -- UnitPowerMax, plain [W PR16]: the world's pools, not the character sheet's
            push(t, "@powerMax", us.pt, us.powerMax)
            local moved = maxSent[us.pt] ~= us.powerMax
            maxSent[us.pt] = us.powerMax
            for pt, r in pairs(us.res) do
                push(t, "@powerMax", pt, r.max)
                moved = moved or maxSent[pt] ~= r.max
                maxSent[pt] = r.max
            end
            -- the client's event for a changed maximum (L1793): the first push moves the boot's sheet to the world's
            -- pools, which a frame-timed answer before the next poll's read must not meet unknown
            if moved then
                push(t, "UNIT_MAXPOWER", "player")
            end
        end
        if k.playerSpeed and ev.speed then
            push(t, "@attackSpeed", ev.speed[1], ev.speed[2])
        end
        if ev.ranged then -- only a world with a ranged hand: the others' streams are unchanged
            push(t, "@rangedSpeed", ev.ranged)
        end
        if k.regenRead and ev.regen then
            for pt, r in pairs(ev.regen) do
                push(t, "@regen", pt, r, ev.regenCasting and ev.regenCasting[pt]) -- not casting, casting
            end
        end
        push(t, "PLAYER_EQUIPMENT_CHANGED")
    end
    local modes, tokens = k.plainPower or {}, k.powerTokens or {}
    local cur, inCombat = {}, false -- our true power by type as the stream has told it; the client's combat flag
    local spentT = -math.huge -- our latest spend's time (a gain in its frame is answered with it)
    comboRead = function(t)
        if k.comboTarget then
            push(t, "@combo", "target", comboTgt and comboTgt == comboMob and cur[4] or 0) -- 4: COMBO_POINTS
        end
    end
    local function plainPower(t, pt) -- a plain read of `pt` now, if its mode answers it
        local m = modes[pt]
        if m == "always" or (m == "ooc" and not inCombat) then
            push(t, "@power", pt, cur[pt])
            if pt == 4 then
                comboRead(t)
            end
            push(t, "UNIT_POWER_FREQUENT", "player", tokens[pt] or k.powerToken)
        end
    end
    -- our totem slots' truth: [slot] = the last "totem" event that filled it; `touched`: the slots ever summoned into,
    -- whose reads turn secret in combat (a stream with no totem stays as it was)
    local totems, touched = {}, {}
    local function totemRead(t, slot) -- GetTotemInfo: secret in combat [W PR12] (no spell: a secret answer)
        local tt = totems[slot]
        if inCombat and not k.plain then
            push(t, "@totem", slot)
        elseif tt then
            push(t, "@totem", slot, tt.spell, tt.start, tt.duration)
        else
            push(t, "@totem", slot, 0, 0, 0)
        end
    end
    local function combat(t, on) -- the plain-out-of-combat reads turn secret in combat and plain again after it
        inCombat = on
        if not k.plain then
            for slot = 1, 4 do
                if touched[slot] then
                    totemRead(t, slot)
                end
            end
        end
        for pt, m in pairs(modes) do
            if m == "ooc" then
                if on then
                    push(t, "@power", pt, nil)
                else
                    plainPower(t, pt)
                end
            end
        end
        if on and k.regenRead then
            for pt in pairs(W.rates or {}) do
                push(t, "@regen", pt, nil)
            end
        end
    end
    local castN = 0
    -- a cooldown's pending end (at or after `t`) whose start a restart or a reset supersedes: dropped, or it would end the
    -- new one (a restart on the old end's instant: that end's float sum lands a ulp after the new start)
    local function dropEnds(t, id, ev)
        ev = ev or "@cooldown"
        for i = #list, 1, -1 do
            local e = list[i]
            if e[1] >= t and e[3] == ev and e[4] == id then
                table.remove(list, i)
            end
        end
    end
    local gcdEnd -- the latest GCD's falling edge: its flag and its event (the list entries)
    -- on cooldown and the GCD (the client's GCD spell, `k.gcdSpell`) from `t`: the flags plain (probe W PR4), the times
    -- secret but to a secret-free client; `at` the rise's delivery (a late cast's heard success; never past the end),
    -- its start and end the truth's
    local function cooldown(t, id, d, at)
        at = math.min(at or t, t + d)
        local gcdFlag = id == k.gcdSpell
        -- a GCD pressed on the last one's end: that end's float sum can land a ulp after this rise, or up to a log step
        -- in a replay (W.logStep: each cast's time printed rounded), so it moves back to it (its lower seq keeps it first).
        -- The bound is safe because the log prints cast times in 10 ms steps AND each GCD in whole ms, so a rounding gap is
        -- GCD mod 10 ms (<= 9 ms, <= 10 ms with two roundings); a finer GCD printing would need it re-derived.
        if gcdFlag and gcdEnd and gcdEnd[1][1] > t and gcdEnd[1][1] - t < (W.logStep or 0) + 1e-6 then
            gcdEnd[1][1], gcdEnd[2][1] = t, t
        end
        if not gcdFlag then
            dropEnds(t, id)
        end
        if k.plain then
            push(at, "@cooldown", id, t, d)
            push(t + d, "@cooldown", id, 0, 0)
        else
            push(at, "@cooldown", id, fake.SECRET, fake.SECRET)
            push(t + d, "@cooldown", id)
        end
        local flag = list[#list]
        push(at, "SPELL_UPDATE_COOLDOWN")
        if gcdFlag then
            gcdEnd = { flag, flag } -- Forever sends no SPELL_UPDATE_COOLDOWN at a GCD's end
        else
            push(t + d, "SPELL_UPDATE_COOLDOWN")
        end
    end
    local deltas, dseq = {}, 0 -- our power's changes as the client's usability sees them: { answer time, delta, power type, true time, seq } (a
    -- form change: { t, form, "form", seq }; byTime orders by the last field)
    -- the answers' view of us: our form as of the answer's time (a form change is a delta), the rest live
    local now = setmetatable({}, { __index = us })
    for _, ev in ipairs(W.truth) do
        if ev.kind == "prepull" then
            now.form = ev.form
            break
        end
    end
    local function formDelta(t, form)
        dseq = dseq + 1
        deltas[#deltas + 1] = { t, form, "form", dseq }
    end
    -- (k.bands) the power the bars show at t: the pool, moved by the two knobs.
    local function pushShown(t, pt)
        if not k.bandPower then
            return
        end
        local r = pt ~= us.pt and us.res[pt] or nil
        local v, max = cur[pt], r and r.max or us.powerMax
        local full = v >= max
        for _, x in ipairs(late) do
            if x[2] == pt then
                v = v + x[3]
            end
        end
        if not full and k.bandLead ~= 0 and tick[pt] then
            v = v + k.bandLead * tick[pt]
        end
        push(t, "@lhv", "power", "player", pt, math.max(0, math.min(max, v)), max)
    end
    local function showSpends(t) -- the late spends due by t (in the order they were paid)
        while late[1] and late[1][1] <= t do
            local x = table.remove(late, 1)
            pushShown(x[1], x[2])
        end
    end
    local function read(ev)
        local t, kind = ev.t, ev.kind
        -- a cast's own aura and avoid rows arrive in its success frame (captures: about 2% of own target rows precede the success by 1-17 ms; aura order unmeasured, AX3; ledger L1779)
        if t - doneFrom < M.FRAME and (kind == "aura" or (ev.act and ev.src == us and ev.dst ~= us)) then
            t = doneAt
        end
        -- the metrics' truth time; `tp` the client's view of this row's power (a late cast's own spend: its success)
        local tTruth, tp = t, nil
        if math.abs(t - holds.from) < M.FRAME and M.RESULT[kind] and (ev.src == nil or ev.src == us) then
            t = holds.at -- a late cast's own result
        end
        showSpends(t)
        if kind == "prepull" then -- 0.5 s before the pull: the cache, then the target 0.1 s later
            formDelta(t, ev.form)
            if ev.form ~= 0 then -- a fight that starts in a form (the loop's consecutive fights)
                push(t, "@form", ev.form)
                push(t, "UPDATE_SHAPESHIFT_FORM")
            end
            cache(t, ev)
            if k.bands then -- the library's player sources: our health, each power (sorted: the stream must be stable)
                push(t, "@lhv", "health", "player", nil, hp[us], us.healthMax)
                local pts = { us.pt }
                for pt in pairs(us.res) do
                    pts[#pts + 1] = pt ~= us.pt and pt or nil
                end
                table.sort(pts)
                for _, pt in ipairs(pts) do
                    local r = pt ~= us.pt and us.res[pt] or nil
                    local v = cur[pt]
                    if v == nil then
                        v = r and us.res0[pt] or us.power0
                    end
                    if k.bandPower then
                        push(t, "@lhv", "power", "player", pt, v or 0, r and r.max or us.powerMax)
                    end
                end
            end
            targets(t + 0.1, ev)
            local v = ev.targets[us]
            if k.plain and v then
                push(t + 0.1, "@health", "target", v.health, v.healthMax)
            end
        elseif kind == "pull" then
            combat(t, true)
            push(t, "@combat", true)
            if not k.plain then
                push(t, "@auraError", "target", true) -- spec §3.1: the target's auras raise in combat
                if k.secretPlayerAuras then
                    push(t, "@auraError", "player", true)
                end
            end
            push(t, "PLAYER_REGEN_DISABLED")
            if k.enterCombat then
                push(t, "PLAYER_ENTER_COMBAT")
            end
        elseif kind == "stop" then
            push(t, "@combat", false)
            combat(t, false)
            if not k.plain then
                push(t, "@auraError", "target", false)
                if k.secretPlayerAuras then
                    push(t, "@auraError", "player", false)
                end
            end
            cache(t, ev)
            push(t, "PLAYER_REGEN_ENABLED")
        elseif kind == "form" then -- after its cast's success (Forms.lua, Q2)
            formDelta(t, ev.form)
            push(t, "@form", ev.form)
            push(t, "UPDATE_SHAPESHIFT_FORM")
            if ev.damage then -- out of combat: the caches read the form's own
                cache(t, ev)
            end
        elseif kind == "target" then
            targets(t, ev)
        elseif kind == "move" and ev.src == us then
            push(t, "@distance", "target", ev.distance)
        elseif kind == "swing" and ev.src == us then
            push(t, "PLAYER_SWING", ev.speed, ev.hand - 1)
            if ev.sameMs then -- the behaviour's roll (P log 2: 3 of 87)
                outcome(t, { dst = ev.ourTarget, ourTarget = ev.ourTarget, act = ev.sameMs, amount = 0 }, 3)
            end
        elseif kind == "land" then
            outcome(t, ev, 1, ev.hand, ev.swing.t)
        elseif kind == "strike" and ev.src ~= us then -- G 177249/177250: WOUND 0, then the damage 1 ms later
            outcome(t, { dst = ev.dst, ourTarget = ev.ourTarget, act = "WOUND", amount = 0, school = 1 }, 2)
            outcome(t + 0.001, ev, 2)
        elseif kind == "strike" then
            castN = castN + 1
            local frame = { dst = ev.dst, ourTarget = ev.ourTarget, act = "WOUND", amount = 0, school = 1 }
            ev.castT = t -- the strike's outcome row is our cast's (the detection suite's truth, K2); its WOUND 0 frame is not
            local g, sid = "Cast-" .. castN, spellID(ev.spell)
            -- shortcut: the strike's SENT in its frame (the client's comes at the queueing press); move it to the
            -- "queue" event when a suite reads the gap
            sent(t, ev.onUs, g, sid)
            if ev.order == 1 then -- P log 1's order, then the brief's: swing and success either way round
                castEv(castDone(t, ev), ev.onUs, "UNIT_SPELLCAST_SUCCEEDED", g, sid)
                outcome(t, frame, 1)
                push(t, "PLAYER_SWING", ev.speed, 0)
            else
                push(t, "PLAYER_SWING", ev.speed, 0)
                outcome(t, frame, 1)
                castEv(castDone(t, ev), ev.onUs, "UNIT_SPELLCAST_SUCCEEDED", g, sid)
            end
            outcome(t + 0.001, ev, 1)
            for _, id in ipairs(ev.ids or { spellID(ev.spell) }) do
                push(t, "@current", id, false) -- IsCurrentSpell: no longer queued
                if (ev.cd or 0) > 0 then -- a queued strike's cooldown, from its swing (every rank)
                    dropEnds(t, id)
                    push(t, "@cooldown", id, k.plain and t or fake.SECRET, k.plain and ev.cd or fake.SECRET)
                    if k.plain then
                        push(t + ev.cd, "@cooldown", id, 0, 0)
                    else
                        push(t + ev.cd, "@cooldown", id)
                    end
                end
            end
            if (ev.cd or 0) > 0 then
                push(t, "SPELL_UPDATE_COOLDOWN")
                push(t + ev.cd, "SPELL_UPDATE_COOLDOWN")
            end
        elseif kind == "totem" and ev.src == us then -- our summon or its end: the slot's read, then its event
            totems[ev.slot], touched[ev.slot] = ev.start > 0 and ev or nil, true
            totemRead(t, ev.slot)
            push(t, "PLAYER_TOTEM_UPDATE", ev.slot)
        elseif kind == "queue" or kind == "unqueue" then -- our on-next-swing press (IsCurrentSpell, plain)
            for _, id in ipairs(ev.ids or { spellID(ev.spell) }) do
                push(t, "@current", id, kind == "queue")
            end
        elseif kind == "aura" then -- ours on the player (plain), ours on the target (raising in combat)
            if ev.dst ~= us then
                onMob[ev.dst] = onMob[ev.dst] or {}
                onMob[ev.dst][ev.aura] = ev.stacks > 0 and ev or nil
            end
            if k.viewer and (ev.src == nil or ev.src == us) then
                mine[ev.dst] = mine[ev.dst] or {}
                mine[ev.dst][ev.aura] = ev.stacks > 0 and ev.expires or nil
            end
            local unit = ev.dst == us and "player" or (ev.dst == ev.ourTarget and "target" or nil)
            if unit then
                if unit == "target" then -- a world without a prepull's target event (the unit specs)
                    auraTarget = ev.dst
                end
                push(t, "@aura", unit, ev.aura, ev.stacks, ev.expires, ev.duration)
                if k.auraBands and unit == "player" then -- (aura-bands arm) the count text the library decodes
                    push(t, "@lhv", "aura", "player", ev.aura, ev.stacks)
                end
                push(t, "UNIT_AURA", unit)
                if k.viewer then -- the Cooldown Manager's item shows or hides 3-5 ms later (CV §2); a partner's copy
                    -- (an aura event with another source) lights none of our items (F10, CDM-P)
                    local src = (ev.src == nil or ev.src == us) and "player" or "party1"
                    -- the same draw as before; viewerLag (the edge-anchor stress arms only) on both edges
                    local vk, vt = unit .. ev.aura, t + W.mrng.int(3, 5) / 1000 + (k.viewerLag or 0)
                    local late = W.lateLight -- a verdict arm's late lights: { share, lo, hi } s, from W.lrng alone
                    if late and ev.stacks > 0 and W.lrng.next() < late[1] then
                        vt, W.lateN = vt + late[2] + W.lrng.next() * (late[3] - late[2]), (W.lateN or 0) + 1
                    end
                    -- an edge on the new target read after its change but falling before the re-read: the re-read
                    -- sees it (the list above was taken at the change's read), so it follows the push
                    if unit == "target" and ev.dst == viewerTarget and vt < retargetAt then
                        vt = retargetAt + 1e-6
                    end
                    if viewerLast[vk] and vt <= viewerLast[vk] then -- a set and a clear at one instant stay in order
                        vt = viewerLast[vk] + 1e-6
                    end
                    viewerLast[vk] = vt
                    push(vt, "@viewer", unit, ev.aura, ev.stacks > 0, src)
                end
            end
        elseif kind == "item" and ev.src == us then -- a bag count, plain [W PR13]; nothing reads its BAG_UPDATE
            push(t, "@itemCount", ev.item, ev.count)
        elseif kind == "pet" and ev.src == us then -- our pet unit, plain [W PR14], then the client's UNIT_PET
            push(t, "@pet", ev.up, ev.pt, ev.petPower)
            push(t, "UNIT_PET", "player")
        elseif kind == "petPower" and ev.src == us then -- UnitPower("pet") (unprobed with a pet out: plain here; a
            -- pet's UNIT_POWER_FREQUENT reaches no frame of ours, the belief's poll 13 reads it)
            push(t, "@petPower", ev.petPower)
        elseif kind == "stealthed" then -- IsStealthed (plain: no SecretWhen* flag) and its event
            push(t, "@stealthed", ev.on)
            push(t, "UPDATE_STEALTH")
        elseif kind == "combo" and ev.src == us then -- (lane FMT) our combo points moved to that mob
            comboMob = ev.on
            comboRead(t)
        elseif kind == "kill" then -- 2026-10-22 kill-events capture: PARTY_KILL with the blow when ours; UNIT_DIED and
            -- PLAYER_TARGET_DIED `died` later; the clear by kind (killTiming); the corpse answers softinteract
            if comboMob and ev.dst == comboMob then -- (lane FMT) the points die with their mob
                comboMob = nil
                comboRead(t)
            end
            local kt, c = k.killTiming, ev.cause or {}
            local clear = t + kt.strikeClear -- an instant's (its row came in its frame)
            if c.kind == "swing" then
                clear = t + kt.meleeClear
            elseif c.flight then
                clear = t + kt.died + kt.flightClear
            end
            if ev.src == us then
                push(t, "PARTY_KILL", us.guid, ev.dst.guid)
            end
            push(t + kt.died, "UNIT_DIED", ev.dst.guid)
            plateGone(t + kt.died, ev.dst)
            if k.platesDie then -- (mobHealths worlds, lane x5) the plate reads plainly dead (live: ~0.25 s before REMOVED)
                push(t + kt.died, "@dead", plate[ev.dst], true)
            end
            if ev.dst == ev.ourTarget then
                push(t + kt.died, "PLAYER_TARGET_DIED")
                push(t + kt.died, "@dead", "target", true)
                targetDied = true
                push(clear, "@guid", "target", nil)
                push(clear, "@guid", "softinteract", ev.dst.guid)
                cleared[ev.dst] = clear
                push(clear, "PLAYER_TARGET_CHANGED")
                retarget(clear, nil)
                push(clear, "UNIT_HEALTH", "target")
            end
            local left = false
            for _, e in ipairs(mobs) do
                left = left or (not e.dead and e.target == us)
            end
            -- after the killing row (Rogue capture: about 1 s after the kill); our own death ends combat too (L2125)
            if not left or ev.dst == us then
                local te = t + M.COMBAT_END
                push(te, "@combat", false)
                combat(te, false)
                if not k.plain then
                    push(te, "@auraError", "target", false)
                    if k.secretPlayerAuras then
                        push(te, "@auraError", "player", false)
                    end
                end
                push(te, "PLAYER_REGEN_ENABLED")
            end
        -- our cast IDs plain (docs/superpowers/specs/2026-10-16-forever-protection-design.md §1.1)
        elseif kind == "cast" and ev.src == us then -- others' secret (G 49873)
            castN = castN + 1
            -- a replay's cast (`shows`, a power type): the client refuses a press it cannot pay, so it showed every such gain
            -- older than this one before it. A log's instant holds the swing's gain (due 0.1 s after it) and the press together, and the
            -- answers must not read the gain on the spent pool (SWING-135 (c)). Never a loop's: its driver presses on them.
            if ev.shows then
                for _, d in ipairs(deltas) do
                    if d[3] == ev.shows and d[1] > t - 1e-6 and d[4] < t - M.FRAME then
                        d[1] = t - 1e-6
                    end
                end
            end
            local gcdFirst = ev.gcd and k.gcdSpell and ev.order == 2
            if gcdFirst then
                cooldown(t, k.gcdSpell, ev.gcd)
            end
            local guid, bar, id = "Cast-" .. castN, nil, spellID(ev.spell)
            local tc = math.max(t + (ev.jitter or 0), castHeard) -- cast-event latency (K10), recorded on the truth by the behaviour
            if ev.jitter then -- only a late cast moves the next one (a world without latency: as before, whatever its row order)
                castHeard = tc
            end
            -- the lag arms' world knob only (not detect's K10); never on the plain oracle (its self-check: the truth)
            local heard = ev.jitter and W.castJitter and not k.plain and tc or nil
            if heard then
                holds.from, holds.at, tp = t, tc, tc
                holds[#holds + 1] = { t, tc }
            end
            if ev.hard then -- the start's castGUID; UnitCastingInfo answers nothing from the success on
                castN, guid, bar, castOpen = castN - 1, "Cast-" .. hardN, "Bar-" .. hardN, false
                push(tc, "@casting", nil)
            elseif ev.chanEnds then
                chanN = castN
                sent(tc, ev.onUs, guid, id)
                push(tc, "@channel", t * 1000, ev.chanEnds * 1000, id)
                castEv(tc, ev.onUs, "UNIT_SPELLCAST_CHANNEL_START", guid, id)
            else
                sent(tc, ev.onUs, guid, id) -- an instant's SENT, the same ms
            end
            castEv(castDone(tc, ev), ev.onUs, "UNIT_SPELLCAST_SUCCEEDED", guid, id, bar)
            if ev.swing then -- a replay's strike (a world's is a "strike"): 230 of 230 live, 0 or 1 ms after the success
                push(tc, "PLAYER_SWING", ev.swing, 0)
            end
            if (ev.cd or 0) > 0 then
                for _, rid in ipairs(ev.ids or { id }) do
                    cooldown(t, rid, ev.cd, heard)
                end
            elseif ev.held then -- cooldown on event: held (isEnabled false, its length filled) until the release
                -- (probe 2026-11-27: one read, out of combat). UNCAPTURED: SPELL_UPDATE_COOLDOWN at the hold's start,
                -- and the false read in combat (FR-1 saw isEnabled plain, true); probe: in combat, Divine Favor held,
                -- /dump C_Spell.GetSpellCooldown(20216) and an event trace of SPELL_UPDATE_COOLDOWN at the press
                for _, rid in ipairs(ev.ids or { id }) do
                    dropEnds(t, rid)
                    push(
                        heard or t,
                        "@cooldown",
                        rid,
                        k.plain and t or fake.SECRET,
                        k.plain and ev.held or fake.SECRET,
                        "held"
                    )
                end
                push(heard or t, "SPELL_UPDATE_COOLDOWN")
            end
            if ev.gcd and k.gcdSpell and not gcdFirst then
                cooldown(t, k.gcdSpell, ev.gcd)
            end
            if ev.hard then
                castEv(tc, ev.onUs, "UNIT_SPELLCAST_STOP", guid, id, bar)
            end
        elseif kind == "cooldown" and ev.src == us then -- a held cooldown starts (cooldown on event, W.emit)
            for _, rid in ipairs(ev.ids) do
                cooldown(tTruth, rid, ev.cd, t)
            end
        elseif kind == "castStart" and ev.src == us then -- our hard cast: SENT, UnitCastingInfo, START, the GCD
            castN = castN + 1
            hardN, castSpell, castOpen, castFrom, castTo = castN, ev.spell, true, t, ev.ends
            local g, id, bar = "Cast-" .. castN, spellID(ev.spell), "Bar-" .. castN
            local ts = math.max(t, castHeard) -- heard after the last cast's late success (the bar's times stay the truth's)
            sent(ts, ev.onUs, g, id)
            push(ts, "@casting", t * 1000, ev.ends * 1000)
            castEv(ts, ev.onUs, "UNIT_SPELLCAST_START", g, id, bar)
            if ev.gcd and k.gcdSpell then
                cooldown(t, k.gcdSpell, ev.gcd) -- the truth GCD: a later start would end it past the next GCD's rise
            end
        elseif kind == "castStop" and ev.src == us then -- capture b: a death is FAILED then STOP in one ms, then three
            -- INTERRUPTED with no castBarID 0.15 s later; a move is INTERRUPTED (castBarID 5th), STOP 1 ms later, then two;
            -- each echoed on targettarget while our target targets us
            local g, id, bar = "Cast-" .. hardN, spellID(ev.spell), "Bar-" .. hardN
            local t = math.max(t, castHeard) -- heard in order too (after its START)
            castOpen = false
            push(t, "@casting", nil)
            if ev.cause == "move" then
                castEv(t, ev.onUs, "UNIT_SPELLCAST_INTERRUPTED", g, id, nil, bar)
                castEv(t + 0.001, ev.onUs, "UNIT_SPELLCAST_STOP", g, id, bar)
                for _ = 1, 2 do
                    castEv(t + 0.15, ev.onUs, "UNIT_SPELLCAST_INTERRUPTED", g, id, nil, nil)
                end
            else
                castEv(t, ev.onUs, "UNIT_SPELLCAST_FAILED", g, id, bar)
                castEv(t, ev.onUs, "UNIT_SPELLCAST_STOP", g, id, bar)
                for _ = 1, 3 do
                    castEv(t + 0.15, ev.onUs, "UNIT_SPELLCAST_INTERRUPTED", g, id, nil, nil)
                end
            end
        elseif kind == "refused" and ev.src == us then -- a cast refused at its start (range, line of sight): K15
            castN = castN + 1
            local g, id = "Cast-" .. castN, spellID(ev.spell)
            local t = math.max(t, castHeard) -- heard in order too
            sent(t, ev.onUs, g, id)
            castEv(t, ev.onUs, "UNIT_SPELLCAST_FAILED", g, id, nil)
        elseif kind == "plateOff" then -- soft-targeting log: the removal still answers the GUID; the plate goes after
            push(t, "NAME_PLATE_UNIT_REMOVED", plate[ev.mob])
            plateGone(t, ev.mob)
            push(t + 0.001, "@guid", plate[ev.mob], nil)
        elseif kind == "plateOn" then
            push(t, "@guid", plate[ev.mob], ev.mob.guid)
            push(t, "NAME_PLATE_UNIT_ADDED", plate[ev.mob])
            plateBand(t, ev.mob)
        elseif kind == "channelStop" and ev.src == us then -- its end or a clip: UnitChannelInfo empty, then the stop
            push(t, "@channel", nil)
            castEv(t, ev.onUs, "UNIT_SPELLCAST_CHANNEL_STOP", "Cast-" .. chanN, spellID(ev.spell))
        elseif kind == "itemCooldown" and ev.src == us then -- an item's cooldown from `t` (a use, or its category's
            -- hold: replay.lua sends only a longer one): C_Item.GetItemCooldown, the times plain by the knob, and
            -- SPELL_UPDATE_COOLDOWN at both edges (UNCAPTURED: no capture holds an active item cooldown, G6)
            dropEnds(t, ev.item, "@itemCooldown")
            push(t, "@itemCooldown", ev.item, k.plain and t or fake.SECRET, k.plain and ev.cd or fake.SECRET)
            push(t + ev.cd, "@itemCooldown", ev.item, k.plain and 0 or nil, k.plain and 0 or nil)
            push(t, "SPELL_UPDATE_COOLDOWN")
            push(t + ev.cd, "SPELL_UPDATE_COOLDOWN")
        elseif kind == "cdreset" and ev.src == us then -- a cooldown finished early (W.resetCooldown): every rank ready
            for _, id in ipairs(ev.ids) do
                dropEnds(tTruth, id)
                push(t, "@cooldown", id, k.plain and 0 or nil)
            end
            push(t, "SPELL_UPDATE_COOLDOWN")
        elseif kind == "cast" and party[ev.src] then
            push(t, "UNIT_SPELLCAST_SUCCEEDED", party[ev.src], fake.SECRET, fake.SECRET)
        elseif kind == "proc" and ev.src == us then -- G5: the wound on the target, then a heal of the same amount on us, same ms
            outcome(t, ev, 1)
            outcome(t, { dst = us, onUs = ev.onUs, act = "HEAL", amount = ev.amount, school = 1 }, 0)
        elseif
            k.lostAvoid
            and not k.plain
            and ev.src == us
            and ev.dst ~= us
            and ev.act ~= "WOUND"
            and ev.act ~= "HEAL"
        then -- (lostAvoid) our press's avoid row: none
        elseif ev.act and ev.dst then -- another source's outcome, our DoT's tick, a hit on us or on someone else
            local tr = t
            if (k.takenLag or 0) > 0 and ev.dst == us and ev.act == "WOUND" then -- the hit row on us, later (DM §2)
                tr = t + k.takenLag + W.mrng.next() * 0.18 - 0.09
            end
            outcome(tr, ev, (ev.src == us) and 1 or 2)
        end
        if k.meter then
            meter(t, ev)
        end
        local hv = ev -- whose health a secret-free client reads now: our white swing's at its row (healthAtSwing off)
        if not k.healthAtSwing and ev.ours then
            hv = nil
        elseif not k.healthAtSwing and kind == "land" and ev.swing and ev.swing.health then
            hv = ev.swing
        end
        if k.plain and hv and hv.health and ev.dst == ev.ourTarget then -- a secret-free client's target health
            push(t, "@health", "target", hv.health, ev.dst.healthMax)
        end
        if k.bands and (ev.act == "WOUND" or ev.act == "HEAL") and ev.dst and ev.health then -- world.lua's snapshot
            hp[ev.dst] = ev.health
            if ev.dst == bandTarget then
                push(t, "@lhv", "health", "target", nil, ev.health, ev.dst.healthMax)
            end
            if plateUp[ev.dst] then
                push(t, "@lhv", "health", plate[ev.dst], nil, ev.health, ev.dst.healthMax)
            end
            if ev.dst == us then
                push(t, "@lhv", "health", "player", nil, ev.health, us.healthMax)
            end
        end
        if ev.power or ev.resCur then
            -- `tv` the client's view of the change (a late cast's own: its success), `tr` its truth time
            -- shortcut: a plain power read between a late cast's truth and its success shows its spend early; only
            -- combo points read plain in combat (no regen moves them there); hold `cur` too if a regen power reads plain
            -- (a regen row inside the window also sets `cur` to the spent pool, which a bands arm would show early; no
            -- arm combines bands with castJitter, ab.lua: hold `cur` to the heard time before one does)
            local pt, tv, tr = ev.resCur and ev.pt or us.pt, tp or t, tTruth
            local was = cur[pt]
            cur[pt] = ev.resCur or ev.power
            if k.bands then
                if kind == "regen" then
                    tick[pt] = ev.rage
                elseif k.spendFirst < 0 and ev.cost and kind ~= "decay" then
                    late[#late + 1] = { tv - k.spendFirst, pt, ev.cost }
                end
                pushShown(tv, pt)
            end
            if k.plain and ev.power then -- a secret-free client's power, and its event
                push(tv, "@power", k.powerType, ev.power)
                push(tv, "UNIT_POWER_FREQUENT", "player", k.powerToken)
            end
            plainPower(tv, pt)
            dseq = dseq + 1
            local d = (ev.rage or 0) - (ev.cost or 0)
            if cur[pt] ~= was + (ev.rage or 0) - (ev.cost or 0) then -- world.lua's own sum: the pool clipped it
                d = cur[pt] - was -- what it took (L2485): else a spend that overtakes the gain leaves the answers over the truth
            end
            -- a gain in the frame of a spend reaches the answers with it, either order (UNMEASURED: one server update
            -- carries both, as an avoid's refund with its cost or a swing's rage with a press at its instant)
            local when = tv + k.usableDelay
            if ev.cost then
                when, spentT = tv, tr
                for _, x in ipairs(deltas) do
                    if x[3] ~= "form" and x[1] > tv and tr - x[4] < M.FRAME then
                        x[1] = tv
                    end
                end
            elseif tr - spentT < M.FRAME then
                -- the frame's answers wait for this gain: the spend's (and what moved to it) at this gain's time, so
                -- no answer shows a gain before it happened; a shift's form in the frame moves with its entry rule
                -- (a form delta is { t, form, "form", seq }: x[1] >= spentT already puts it in the frame)
                when = tv
                for _, x in ipairs(deltas) do
                    if x[1] >= spentT and x[1] < tv and (x[3] == "form" or tr - x[4] < M.FRAME) then
                        x[1] = tv
                    end
                end
            end
            deltas[#deltas + 1] = { when, d, pt, tr, dseq }
            if ev.power then
                push(tr, "@truth", ev.power) -- the metrics' truth (harness design §3.3), no client answer
            end
        end
    end
    -- usability: the content's answers, or the fake spec's costs against our power (as the client answers them)
    local answers = k.usable
    if answers == true then
        answers = {}
        for i, c in ipairs(M.COSTS) do
            local cost = c[2]
            answers[i] = {
                c[1],
                function(_, _, p)
                    return p >= cost, p < cost
                end,
            }
        end
    end
    local usable, power, view = {}, us.power0 or 0, {} -- the client's view of our power from the start (`power0`)
    for pt, v in pairs(us.res0 or {}) do
        view[pt], cur[pt] = v, v
    end
    cur[us.pt] = power -- the pool the fight starts at, as `res0`'s: the first change is measured from it
    obs.ahead = 0 -- how far the world had run past an answer's time when it was evaluated (its look-ahead, L1793)
    -- `before`: the pool before this instant's heard deltas (default: now's)
    local function answer(t, before)
        local inHold = false
        for _, h in ipairs(holds) do
            if t >= h[1] and t < h[2] then -- a late cast's results are in the world, not heard yet
                -- Inside it only a short flip the heard pool caused is given (HARNESS-2, T3; review F1): the same answer
                -- on the pool before the instant's heard deltas must not have been short, else the world's own
                -- unheard result moved it and it waits with them (at most castJitter). shortcut: a heard spend that
                -- crosses a cost the held cast has just raised still passes; the exact rule reads the world as of the
                -- window's start (a snapshot: upgrade if a lag arm hinges on it).
                inHold = true
            end
        end
        obs.ahead = math.max(obs.ahead, W.t - t)
        local flipped = false
        for _, u in ipairs(answers) do
            local ok, short = u[2](W, now, power, view)
            local st = ok and 1 or (short and 2 or 3)
            if inHold and st == 2 then
                local ok0, short0 = u[2](W, now, before or power, view)
                if short0 then -- short on the earlier pool too: not the heard pool's flip
                    st = usable[u[1]]
                end
            elseif inHold then
                st = usable[u[1]] -- usable / unusable wait
            end
            if usable[u[1]] ~= st then
                usable[u[1]] = st
                push(t, "@usable", u[1], st)
                flipped = true
            end
        end
        if flipped then
            push(t, "SPELL_UPDATE_USABLE")
        end
    end
    if answers then -- the answers before anything happens (no event: the client's state at login)
        for _, u in ipairs(answers) do
            local ok, short = u[2](W, now, power, view)
            usable[u[1]] = ok and 1 or (short and 2 or 3)
            push(0, "@usable", u[1], usable[u[1]])
        end
    end
    if k.plain then
        push(0, "@power", k.powerType, us.power)
    end
    -- the bags, the pet and the stats at login (no event)
    local ids = {}
    for id in pairs(us.bags0 or {}) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    for _, id in ipairs(ids) do
        push(0, "@itemCount", id, us.bags0[id])
    end
    if us.pet0 then
        push(0, "@pet", us.pet0.up, us.pet.pt, us.pet0.power)
    end
    if us.stats then
        push(0, "@stats", us.stats)
    end
    if k.forms then
        push(0, "@forms", k.forms)
    end
    for pt in pairs(modes) do -- the client's state at login (no event)
        cur[pt] = cur[pt] or 0 -- a type the character has not
        if modes[pt] ~= "never" then
            push(0, "@power", pt, cur[pt])
        end
    end
    local function byTime(a, b)
        return a[1] < b[1] or (a[1] == b[1] and a[#a] < b[#b])
    end
    local function bySeq(a, b)
        return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2])
    end
    --- The earliest time this observer has work at, or nil: a truth row not read yet (a press made after the last
    --- step), or an answer still waiting (a gain's usableDelay). The loop runs the world only to it first, so the
    --- answer reads the world as of its own time (L1793; obs.ahead).
    function obs.due()
        local d = W.truth[cursor + 1] and W.truth[cursor + 1].t
        for _, x in ipairs(deltas) do
            d = (d == nil or x[1] < d) and x[1] or d
        end
        return d
    end
    function obs.step(tEnd)
        local truth = W.truth
        while truth[cursor + 1] and truth[cursor + 1].t <= tEnd do
            cursor = cursor + 1
            read(truth[cursor])
        end
        showSpends(tEnd)
        if answers then
            table.sort(deltas, byTime)
            local keep = {}
            local before = power
            for i, d in ipairs(deltas) do
                if d[1] <= tEnd then
                    if i > 1 and deltas[i - 1][1] ~= d[1] then
                        before = power -- the pool before this instant's deltas
                    end
                    -- unclamped: each delta is what the pool took, so once all are heard this is the pool, in any order
                    if d[3] == "form" then
                        now.form = d[2]
                    elseif d[3] == us.pt or not us.res[d[3]] then
                        power = power + d[2]
                    else
                        view[d[3]] = view[d[3]] + d[2]
                    end
                    local nx = deltas[i + 1]
                    if not (nx and nx[1] == d[1]) then -- one answer per instant: a shift's form and its entry rule together
                        answer(d[1], before)
                    end
                else
                    keep[#keep + 1] = d
                end
            end
            deltas = keep
            if tEnd < math.huge then
                answer(tEnd)
            end
        end
        for i = #holds, 1, -1 do -- a later step answers no earlier time
            if holds[i][2] <= tEnd then
                table.remove(holds, i)
            end
        end
        table.sort(list, bySeq)
        local first, keep = s.n + 1, {}
        for _, e in ipairs(list) do
            if e[1] <= tEnd then
                local i = s.n + 1
                s.n = i
                s.t[i], s.ev[i], s.a1[i], s.a2[i], s.a3[i], s.a4[i], s.a5[i] = e[1], e[3], e[4], e[5], e[6], e[7], e[8]
                s.src[i], s.hand[i], s.swingT[i], s.actor[i], s.castT[i] = e[9], e[10], e[11], e[12], e[13]
            else
                keep[#keep + 1] = e
            end
        end
        list = keep
        return first, s.n
    end
    return obs
end

--- The whole client stream of a finished world `W` under knobs `k` (one step to the end of time).
function M.observe(W, k)
    local obs = M.new(W, k)
    obs.step(math.huge)
    return obs.s
end

return M
