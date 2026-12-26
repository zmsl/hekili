-- tests/Game/harness/replay.lua (wowsims packs plan, docs/superpowers/plans/2026-10-19-wowsims-packs.md, Task 3): a
-- wowsims/forever debug log (tools/wowsims/export.lua) as the headless loop's world. `parse` reads the log;
-- `new` binds it to a booted instance's class data (spell ID -> ability key, aura durations) and gives loop.run its one
-- injection (`o.replay`): the world factory, wowsims's decisions and its next cast after a tick. The truth is the
-- log's: casts at their completion, a hard cast's bar from its Casting line (UNIT_SPELLCAST_START), a `channeled`
-- ability's channel from its cast to its aura's fade (else its declared `cast`), powers (ours and our pet's) as the
-- logged after-values (a credited stretch of regen ticks one value a tick, at each tick's own time; no regen ticks
-- of the world's own; the client
-- still reads the content's rate, mana's from the log's regen lines: M.manaRegen), our auras and the target's with
-- the duration the client shows (the log's run to a natural fade, the declared one to a removal: a fade after one of
-- our Casting or Completed cast lines in its timestamp), each fade a removal at its time, the content's hidden auras
-- in the truth only, spells landing at once, a white swing's outcome one landing lag after its swing (M.LAND; wowsims
-- logs both at once, with the swing's rage), the mob's health at 20% from the execute phase's start (wowsims's is the
-- last 20% of the duration) and never dead, our distance to it (the request's, then the log's Movement stacks), and
-- the target's Hit, Parry, Dodge and Block of its swings on us (parry-haste spec §4, gap AH; a crit or crush is not), a
-- plain "Hit for N" as a WOUND (amount N), a partial "Block for N" as the client's WOUND flagged BLOCK_REDUCED (amount N), a "Block for 0" as a full BLOCK, and
-- an on-next-swing strike's Tag 1 cast as its queueing press (IsCurrentSpell; no cast event), its untagged cast as its
-- swing's landing (the cast, and no press for R.next's agreement), its queue aura's fade with no landing as its fall-off
-- (no longer queued).
-- Class-neutral: the content passes its forms, hidden auras, procs and totems; the casts map through the booted
-- instance's own ability set (Hekili.Class, booted as the log's race). Credit: the log format is wowsims/forever's
-- (MIT, https://github.com/wowsims/forever); no code copied.
local world = require("Game.harness.world")
local entities = require("Game.harness.entities")
local observer = require("Game.harness.observer")
local timing = require("Game.harness.timing")

local M = {}

M.PULL = 5 -- the least world time of the log's 0 (a log whose prepull starts after -4.5)
M.LEAD = 0.5 -- the world time of the log's first line at the latest: after the prepull read at 0.1
M.EPS = 1e-6 -- a line's place within its timestamp, as time: a decision falls just before its Casting line
M.STEP = 0.01 -- the log's time resolution: wowsims prints each line's time rounded to 10 ms
-- The GCD-end bridge (observer.lua's cooldown) bound is safe because the log prints cast times in 10 ms steps AND each GCD
-- in whole ms, so a rounding gap is GCD mod 10 ms (<= 9 ms, <= 10 ms with two roundings); a log format with finer GCD
-- printing would need the bound re-derived.
M.TAIL = 0.2 -- the exporter's execute proportion: the last 20% of the duration

-- Our white swing's landing lag per hand: the main hand's median (P log 2, 474 ms) and the off hand's own-swing mode
-- (G5, 703 ms; log 2's off-hand median is 953 ms), no spread. The swing's rage stays at the swing, the log's line, as
-- the game credits it (checkpoint R1, MEASURED 2026-10-20; Families/Resources.lua's owe).
-- shortcut: fixed lags, deterministic; draw from observer.lag when a gate needs the tail.
M.LAND = { observer.DEFAULTS.main.med, observer.DEFAULTS.off.own }

-- wowsims's mana regen: its tick (manaTickDuration, sim/core/mana.go) and the regen lines' OtherID; Tag 1 the casting
-- rate (inside the five-second rule), Tag 2 the not-casting rate.
M.MANA_TICK, M.MANA_REGEN = 0.1, 2
-- the grid of a credited regen stretch's ticks: wowsims's manaTickDuration and EnergyTickDuration, both 100 ms
M.REGEN_TICK = 0.1

-- Fix 31 G4: the spell ID of an unmapped item's use (the log names the item, not its use spell): the client's
-- UNIT_SPELLCAST_SUCCEEDED of a spell no ability has (no kit's ID is 0; Engine/Schema/Spec.lua's items are -101 on).
-- shortcut: its success only, no cast bar for a cast-time item; add the START when a gate needs it.
M.UNMAPPED_SPELL = 0

-- R18: wowsims's OtherActionShoot (proto/common.proto), the ranged auto attack: each completed one is the client's
-- cast success of the content's `rangedSwing` ability (the live client's ranged clock source, Families/Swing.lua), and
-- UnitRangedDamage's speed (the out-of-combat read) is the log's most common gap between two (a speed buff or a
-- delayed shot is the exception), to the 10 ms.
-- shortcut: the cast success only, no swingType 2 PLAYER_SWING (UNMEASURED on Forever; W.startRanged's default too).
M.RANGED_AUTO = 4
-- the least plain main-hand Hit rows a log needs to give the replay world its weapon damage (L2343): Guardian's 4
-- (a Maul build: most swings replaced) gave a 159-176 band that left all 5 glances loose and lost their credits
M.MIN_HITS = 10
M.REFUND = 8 -- wowsims's OtherActionRefund: an avoided ability's resource given back (observer.gains)
M.MOVE = 20 -- wowsims's OtherActionMove: the Movement aura (sim/core/movement.go), its stacks the distance in yards
-- (max(int(d), 1): truncated, so the replay's position can be up to 1 yd short of wowsims's)

-- wowsims's resource names and the client's power types (Enum.PowerType); other names (health) are not powers.
M.POWER = { mana = 0, rage = 1, focus = 2, energy = 3, ["combo points"] = 4 }

-- wowsims's outcome words and the world's { act, flag }.
local OUTCOME = {
    Hit = { "WOUND", "" },
    Crit = { "WOUND", "CRITICAL" },
    Glance = { "WOUND", "GLANCING" },
    Block = { "WOUND", "" },
    CritBlock = { "WOUND", "CRITICAL" },
    Miss = { "MISS", "" },
    Dodge = { "DODGE", "" },
    Parry = { "PARRY", "" },
}

local function secs(s) -- "1.5s", "250ms", "0s" -> seconds
    local v, m = s:match("^([%d.]+)(m?)s$")
    return v and tonumber(v) / (m == "m" and 1000 or 1) or 0
end
-- "SpellID: 1, Tag: 2" -> 1, nil, 2; "OtherID: 3, Tag: 1" -> nil, 3, 1; "ItemID: 4" -> nil, nil, nil, 4
local function ids(s)
    return tonumber(s:match("SpellID: (%d+)")),
        tonumber(s:match("OtherID: (%d+)")),
        tonumber(s:match("Tag: (%-?%d+)")),
        tonumber(s:match("ItemID: (%d+)"))
end

-- One line of our character's (`rest`, after its "[Name (#1)] ") as an event, or nil.
local function ours(rest)
    local b, cast, gcd = rest:match("^Casting {([^}]*)} %(.-Cast Time = (%S+), GCD = (%S+),")
    if b then
        local id, _, tag, item = ids(b)
        local cost = tonumber(rest:match("Cost = ([%d.]+)"))
        return (id or item)
            and { kind = "casting", id = id, item = item, tag = tag, cast = secs(cast), gcd = secs(gcd), cost = cost }
    end
    b = rest:match("^Completed cast {([^}]*)}")
    if b then
        local id, other, tag, item = ids(b)
        return { kind = "completed", id = id, other = other, tag = tag, item = item }
    end
    -- `}[^(]*%(`: a boosted regen line has ", N of it from regen boosts" before its values (L2172)
    local amount, name, src, from, to =
        rest:match("^%a+ ([%d.]+) ([%a ]-) from {([^}]*)}[^(]*%(([%d.]+) %-%-> ([%d.]+)%)")
    if name then
        local id, other, tag = ids(src)
        return {
            kind = "power",
            name = name,
            from = tonumber(from),
            to = tonumber(to),
            amount = tonumber(amount),
            total = tonumber(rest:match("of ([%d.]+) total")), -- the pool's maximum
            buffed = rest:find(" of it from regen buffs", 1, true) ~= nil or nil, -- Evocation's or Innervate's tick
            id = id,
            other = other,
            tag = tag,
            -- credited regen (wowsims e592b30a0e, 62ec921027): "regenerating from S to L in N ticks from F"
            stretch = tonumber(rest:match(" ticks from (%-?[%d.]+)s%.$")) and {
                tonumber(rest:match("regenerating from (%-?[%d.]+)s to")),
                tonumber(rest:match(" in (%d+) ticks from")),
                tonumber(rest:match(" ticks from (%-?[%d.]+)s%.$")),
                tonumber(rest:match("regenerating from %-?[%d.]+s to (%-?[%d.]+)s in")),
            },
        }
    end
    local verb
    verb, b = rest:match("^Aura (%a+): {([^}]*)}")
    if verb then
        local id, _, tag, item = ids(b) -- an OtherID aura (a pre-pull move) is not a spell's
        if item then -- an item's buff: M.new turns it into its aura, if a regen entry names the item
            return { kind = "itemAura", verb = verb, item = item }
        end
        return id and { kind = "aura", unit = "player", verb = verb, id = id, tag = tag }
    end
    local n
    b, n = rest:match("^{([^}]*)} stacks: %d+ %-%-> (%d+)")
    if b then
        local id, other, tag = ids(b)
        if other == M.MOVE then -- the Movement aura's stacks: the yards to the target, whole (0: the move's end)
            return tonumber(n) > 0 and { kind = "move", distance = tonumber(n) } or nil
        end
        return id and { kind = "stacks", unit = "player", id = id, to = tonumber(n), tag = tag }
    end
    local word, tail
    b, word, tail = rest:match("^%[Target 1%] {([^}]*)} tick (%a+)(.*)$")
    local what = b and "tick"
    if not b then
        b, word, tail = rest:match("^%[Target 1%] {([^}]*)} (%a+)(.*)$")
    end
    if b then
        local id, other, tag = ids(b)
        local amount = tonumber(tail:match("for ([%d.]+) damage") or 0)
        local o = OUTCOME[word] or (amount > 0 and OUTCOME.Hit)
        if o then
            what = what or (other == 3 and "swing" or "spell")
            return {
                kind = "hit",
                what = what,
                hand = (tag == 2 or tag == 15) and 2 or 1, -- 15: the off hand's item slot (upstream 8402d10fdf)
                id = id,
                act = o[1],
                flag = o[2],
                amount = amount,
                school = tonumber(tail:match("SpellSchool: (%d+)")), -- the log's school mask (L2343)
                plain = word == "Hit" or nil, -- a plain hit: not a crit, glance or block (L2343: the weapon's range)
            }
        end
    end
end

-- A target line (`rest`, after "[Target 1] ") as an event, or nil.
local function theirs(rest)
    local verb, b = rest:match("^Aura (%a+): {([^}]*)}")
    if verb then
        local id, _, tag = ids(b) -- an OtherID aura (a pre-pull move) is not a spell's
        return id and { kind = "aura", unit = "target", verb = verb, id = id, tag = tag }
    end
    local n
    b, n = rest:match("^{([^}]*)} stacks: %d+ %-%-> (%d+)")
    if b then
        local id, _, tag = ids(b)
        return id and { kind = "stacks", unit = "target", id = id, to = tonumber(n), tag = tag }
    end
    -- its swing on us: a hit, crit, crush, parry, dodge or block (gap AH)
    local avoid = rest:match("^%[[^%]]+ %(#1%)%] {[^}]*} (%a+)")
    local landed = ({ Hit = "", Crit = "CRITICAL", Crush = "CRUSHING" })[avoid]
    if avoid == "Parry" or avoid == "Dodge" then
        return { kind = "taken", act = avoid:upper(), flag = "", amount = 0 }
    elseif landed then
        local n = tonumber(rest:match("} " .. avoid .. " for ([%d.]+) damage") or 0)
        return { kind = "taken", act = "WOUND", flag = landed, amount = n }
    elseif avoid == "Block" then
        local n = tonumber(rest:match("} Block for ([%d.]+) damage") or 0)
        if n > 0 then
            return { kind = "taken", act = "WOUND", flag = "BLOCK_REDUCED", amount = n }
        end
        return { kind = "taken", act = "BLOCK", flag = "", amount = 0 }
    end
end

--- The events of a log's text: { header = { pin, spec, seed, duration, targetLevel, talents = { { id, rank, tree } }
--- }, ev = { { t, kind, ... } } } in line order. Kinds: casting { id | item, tag, cast, gcd, cost }, completed { id, other,
--- tag, item },
--- power { name, from, to, amount, total, id, other, tag }, aura { unit ("player" | "target"), verb ("gained" | "faded" | "refreshed"), id }, itemAura
--- { verb, item } (the log names an item's buff by its item: M.new's aura if a regen entry says which), stacks
--- { unit, id, to }, hit { what ("swing" | "spell" | "tick"), hand, id, act, flag, amount, school (the log's SpellSchool mask, or nil), plain (true for a plain "Hit": not a crit, glance or block) }, move { distance } (our
--- Movement aura's stacks: wowsims's yards to the target, truncated, at least 1, while we move), petPower (our pet's
--- power line: power's fields). Other lines are skipped.
--- The leading aura and stack lines at 0 before any other event are the sim's opening state (`initial`).
function M.parse(text)
    local h, ev = { talents = {} }, {}
    local opening = true
    for line in text:gmatch("[^\n]+") do
        if line:sub(1, 1) == "#" then
            local pin, spec, seed, dur, lvl = line:match("^# wowsims (%x+) (%S+) seed (%d+) (%d+) s target (%d+)")
            if pin then
                h.pin, h.spec, h.seed, h.duration, h.targetLevel =
                    pin, spec, tonumber(seed), tonumber(dur), tonumber(lvl)
            end
            local list = line:match("^# talents (.*)$")
            for id, rank, tree in (list or ""):gmatch("(%d+)=(%d+)@(%d+)") do
                h.talents[#h.talents + 1] = { tonumber(id), tonumber(rank), tonumber(tree) }
            end
        else
            local t, who, rest = line:match("^%[(%-?[%d.]+)%] %[([^%]]+)%] (.*)$")
            t = tonumber(t)
            local e
            if t and who:match(" %(#1%)$") then -- ours, not our pets' ("<Name> (#1) - <Pet>")
                e = ours(rest)
            elseif t and who:match(" %(#1%) %- ") then -- our pet's: only its power lines, as `petPower` (fix 31 G5)
                e = ours(rest)
                e = e and e.kind == "power" and e or nil
                if e then
                    e.kind = "petPower"
                end
            elseif t and who == "Target 1" then
                e = theirs(rest)
            end
            local st = e and e.stretch
            if st then
                -- one power line a credited tick, at the tick's own time F + k x M.REGEN_TICK, at most L (a partial
                -- tick past the stretch's end is credited at its end), with the amount for the time it covers
                -- (L2331: a mana stretch may start between ticks, at a read or the five-second rule's edge), capped
                -- at the after-value
                local s0, n, f, l = st[1], st[2], st[3], st[4]
                local span, got = l - s0, 0
                -- on the grid (every energy stretch, most mana ones): equal ticks, F - S apart, as before L2331
                local grid = math.abs(f - s0 - M.REGEN_TICK) < 1e-6 and math.abs(s0 + n * M.REGEN_TICK - l) < 1e-6
                local dt = grid and f - s0 or M.REGEN_TICK
                for k = 0, n - 1 do
                    -- in time order: after every earlier line at or before the tick's time (review M2: the
                    -- same-timestamp scans read a timestamp's lines as one group)
                    local tt, at = grid and f + k * dt or math.min(f + k * dt, l), #ev + 1
                    while at > 1 and ev[at - 1].t > tt do
                        at = at - 1
                    end
                    local per, to = e.amount / n, nil -- on the grid, or a stretch of no length: an equal share each
                    if not grid and span > 0 then
                        per = math.max(e.amount * (tt - math.max(s0, f + (k - 1) * M.REGEN_TICK)) / span, 0)
                        to = k == n - 1 and e.to or nil -- the last tick ends at the logged after-value
                    else
                        got = k * per
                    end
                    table.insert(ev, at, {
                        kind = e.kind,
                        name = e.name,
                        from = math.min(e.from + got, e.to),
                        to = to or math.min(e.from + got + per, e.to),
                        amount = per,
                        total = e.total,
                        id = e.id,
                        other = e.other,
                        tag = e.tag,
                        buffed = e.buffed,
                        t = tt,
                    })
                    got = got + per
                end
                opening, e = false, nil
            end
            if e then
                e.t = t
                -- a pet power line at [0.00] ends `opening`: opening aura lines after one lose `initial` (none today)
                opening = opening and t == 0 and (e.kind == "aura" or e.kind == "itemAura" or e.kind == "stacks")
                e.initial = opening or nil
                ev[#ev + 1] = e
            end
        end
    end
    return { header = h, ev = ev }
end

--- The mana regen rates per second the log's regen lines show: not casting, casting; nil without any. Each is its
--- tag's most frequent amount a tick (partial ticks at the five-second rule's edges are rarer). A casting rate above
--- the not-casting one is a temporary boost (Innervate: wowsims's casting rate is the mp5 part plus at most all of the
--- spirit part), so the casting rate is then 0; with no not-casting line the casting rate stands for both (a third
--- return true: R.world splits it by the static share and the Spirit). In a log
--- with ticks no buff has a part of, one wowsims prints "of it from regen buffs" (Evocation, Innervate) votes for neither:
--- an Evocation that outlasts the five-second rule has more not-casting ticks than a fight that hardly rests has (Arcane
--- Fire at f93a490633: 448 a second read as the idle rate, 31.75 the true one). In a raid-buffed log every tick carries it.
--- `spirits` ({ [aura id] = true }: the declared auras that raise the Spirit, no casting share): a tick under one votes
--- only if its tag has none without (MANA-FLOOR: Shadow's casting ticks nearly all hold Dark Inspiration, which the
--- belief adds itself). shortcut: a tag whose only ticks without one are partial reads that amount; take the rate from
--- the line's own span if a log shows it
function M.manaRegen(ev, shares, spirits)
    local count, best = { {}, {} }, { 0, 0 }
    local up, boost = {}, 0 -- the declared casting-share auras up (shares: { [aura id] = share }) and their total
    local bcount, bboost, bbest = {}, {}, 0 -- casting ticks under a share aura: count, boost by amount, modal amount
    -- The mode votes on the amount rounded to a millionth of mana (wowsims prints thousandths, so no two real
    -- amounts share a key; the stretch split's equal middle ticks differ only in the last float bits), and each key
    -- reports the first exact amount seen (I2).
    local exact, bexact = { {}, {} }, {}
    local plain = false -- a regen tick no buff has a part of
    local clean, raised = {}, {} -- by tag: it has a tick under no `spirits` aura; the `spirits` auras up
    for _, e in ipairs(ev) do
        if e.kind == "aura" and e.unit == "player" and spirits and spirits[e.id] then
            raised[e.id] = e.verb ~= "faded" or nil
        elseif e.kind == "power" and e.name == "mana" and e.other == M.MANA_REGEN and e.tag ~= nil then
            plain = plain or not e.buffed
            e.raised = next(raised) ~= nil
            clean[e.tag] = clean[e.tag] or not e.raised
        end
    end
    for _, e in ipairs(ev) do
        if e.kind == "aura" and e.unit == "player" and shares and shares[e.id] then
            local was = up[e.id]
            up[e.id] = e.verb ~= "faded" or nil
            boost = boost + ((up[e.id] and 1 or 0) - (was and 1 or 0)) * shares[e.id]
        end
        local tag = e.kind == "power" and e.name == "mana" and e.other == M.MANA_REGEN and e.tag
        tag = not (e.raised and clean[tag]) and tag
        if tag == 1 and boost > 1e-9 then
            local k = math.floor(e.amount * 1e6 + 0.5)
            local n = (bcount[k] or 0) + 1
            bcount[k], bboost[k], bexact[k] = n, boost, bexact[k] or e.amount
            if n > (bcount[bbest] or 0) then
                bbest = k
            end
        elseif (tag == 1 or tag == 2) and not (plain and e.buffed) then
            local k = math.floor(e.amount * 1e6 + 0.5)
            local n = (count[tag][k] or 0) + 1
            count[tag][k] = n
            exact[tag][k] = exact[tag][k] or e.amount
            if n > (count[tag][best[tag]] or 0) then
                best[tag] = k
            end
        end
    end
    local casting, idle = (exact[1][best[1]] or 0) / M.MANA_TICK, (exact[2][best[2]] or 0) / M.MANA_TICK
    -- shortcut: the boosted casting ticks outnumber the unboosted ones (edge partials are no evidence): take the modal
    -- tick b, with spirit part S = (idle - b) / (1 - share) and the unboosted rate b - share x S (exact when the slot's
    -- static casting share is 0; upgrade with the pack's declared one).
    if bbest ~= 0 and (count[1][best[1]] or 0) < bcount[bbest] then
        local b, sh = bexact[bbest] / M.MANA_TICK, bboost[bbest]
        casting = sh < 1 and math.max(0, b - sh * (idle - b) / (1 - sh)) or 0
    end
    if idle == 0 and casting == 0 then
        return nil
    elseif idle == 0 then
        return casting, casting, true
    end
    -- equal to the last float bits (a full casting share: each key's first exact may be a split stretch's) is the idle
    -- rate, not a boost
    return idle, casting <= idle + 1e-9 and math.min(casting, idle) or 0
end

--- The log's pools (M.parse's `ev`): { [powerType] = its first line's before-value }, { [powerType] = its maximum
--- ("of N total") }: the one source of every pool maximum in a replay (the world's, the client's UnitPowerMax and the
--- character's: tests/Forever/helpers/wowsims.lua `logged`).
--- The total prints rounded (wowsims keeps a fractional pool: "6069.700 --> 6069.700 of 6070"), so a gain line capped
--- within that rounding of it names the exact pool (rp-wlk r2: else a full belief sits the rounding over the truth).
--- A maximum that moves before the pull (a pre-pull buff, WLK-120: Affliction's 5690 -> 6070 at -0.66 s) is the pool the
--- fight runs on: the last total at or before 0 s. shortcut: later moves are not followed; take each line's own if a log's
--- maximum moves mid-fight
function M.pools(ev)
    local start0, maxOf = {}, {}
    for _, e in ipairs(ev) do
        local pt = e.kind == "power" and M.POWER[e.name]
        if pt and start0[pt] == nil then
            start0[pt], maxOf[pt] = e.from, e.total
        elseif pt and e.t <= 0 and e.total and math.abs(e.total - maxOf[pt]) > 0.5 then
            maxOf[pt] = e.total
        elseif pt and e.amount > 0 and e.from == e.to and e.total == maxOf[pt] and math.abs(e.to - e.total) <= 0.5 then
            maxOf[pt] = e.to
        end
    end
    return start0, maxOf
end

--- A replay of log `text` bound to booted instance `H`'s class data (abilities by `key`, `id`, `copy`, `cooldown`: a
--- number, else the engine's answer `H.Hekili.State.action[key].cooldown` (talent-modified), else the log's least
--- spacing between two of the key's casts; auras by `id`, `copy`, `duration`). `o.shared` ({ [key] = partner key or
--- keys }: a category cooldown, the content's) puts the partners on the cast's cooldown too, on every member's ranks. `o`: forms ({ spellID, ... }: the client's form index of each form's spell and
--- aura), hidden ({ [auraID] = true }: in the truth, never shown to the client), procs ({ [spellID] = true }: neither a
--- decision nor a cast; a key is a spell ID, every tag of it, or "<spellID>:<tag>", that tag only: a weapon proc logged
--- under its totem's ID), totems ({ [key] = { slot, duration } }: a completed cast of the key summons into that slot,
--- W.summonTotem), speed (the main hand's period; default the log's first two main-hand swings), regen and fsr (the
--- rates the client reads: W.rates, W.fsr; no regen ticks; the loop's world knobs, mana's replaced by the log's), pull (the world time of the log's 0; default the log's
--- earliest line M.LEAD s into the world, at least M.PULL: a -10 s prepull pulls at 10.5). Prepull casts (before the
--- log's 0) are decisions like any other: wowsims counts them as its casts and the engine recommends a pack's precombat
--- list out of combat (each line under its guard against recasting), so an on-GCD one is scored. creatureType: the mob's
--- (`target.creature_type`'s key; the request's mobType: tests/Forever/helpers/wowsims.lua `creatureType`), distance (the request's distanceFromTarget: our yards from the target at the start,
--- W.moveTo; the log's move lines step it; nil: no positions). An ItemID cast maps through the abilities' `item`/`items`:
--- a decision and a cooldown, and the success of the item's use spell when the kit names one (its `copy` in `items`
--- order, L481). notTargeted: the client answers our target's target as not us (UnitIsUnit("targettarget",
--- "player") false) though the mob still swings at us: wowsims's melee stands behind a mob that attacks the raid's tank.
--- alias ({ [logged spell ID] = kit spell ID }): a cast (its Casting and Completed lines) wowsims logs under an ID the
--- client does not cast, replayed as the kit's (a cast the log reports under another spell ID than the client's).
--- stats ({ [index] = value }: UnitStat's, over the world knobs' `stats`): the log's character's, which a loop world's
--- regen may not share.
local function readCooldown(S, key) -- module level: a per-cast read builds no closure
    return S.action[key].cooldown
end

function M.new(text, H, o)
    o = o or {}
    local p = M.parse(text)
    local h = p.header
    -- the pull: the log's earliest line (its prepull, wowsims's doAtValue) M.LEAD into the world, at least M.PULL;
    -- `o.pull` overrides it
    local first = 0
    for _, e in ipairs(p.ev) do
        if not e.initial and e.t < first then
            first = e.t
        end
    end
    local R = {
        header = h,
        pull = o.pull or math.max(M.PULL, M.LEAD - first),
        duration = h.duration or 180,
        targetLevel = h.targetLevel,
        creatureType = o.creatureType,
        notTargeted = o.notTargeted,
    }
    local class = H.Hekili.Class
    -- an item's buff (the log's "Aura gained: {ItemID: n}", the line before its "Gained {"Spirit": ...}"): a class regen
    -- entry's `item` says which aura, so the belief's entry runs over the log's window
    local itemAura = {}
    for _, rs in pairs(class.resources or {}) do
        for _, m in ipairs(rs.state and rs.state.regenMult or {}) do
            local a = m.item and m.aura and class.auras[m.aura]
            if a and a.id then
                itemAura[m.item] = a.id
            end
        end
    end
    for _, e in ipairs(p.ev) do
        if e.kind == "itemAura" and itemAura[e.item] then
            e.kind, e.unit, e.id = "aura", "player", itemAura[e.item]
        end
        -- o.alias: a cast wowsims logs under an ID the client does not cast, as the kit's rank
        if o.alias and e.id and o.alias[e.id] and (e.kind == "casting" or e.kind == "completed") then
            e.id = o.alias[e.id]
        end
    end
    -- a cooldown the kit computes (a function: talent-modified) as the booted engine answers it, or nil (an error
    -- too: the log's spacing stands in); R.world's run instance answers it again at each cast (its state there)
    local function engineCooldown(key)
        local ok, v = pcall(readCooldown, H.Hekili.State, key)
        return ok and tonumber(v) or nil
    end
    -- spell ID -> ability key (every rank), the key's IDs and cooldown; aura ID -> duration
    local keyOf, itemOf, rankIDs, cd, dur, form, spacing, engine, useOf = {}, {}, {}, {}, {}, {}, {}, {}, {}
    local computed = {} -- keys whose cooldown the kit computes: R.world's run instance answers it at each cast
    -- an item in a category (the on-use trinkets): its use answers its cooldown and holds the other members (apply)
    local itemGroups = world.itemCategories(class)
    local keys = {}
    for key, a in pairs(class.abilities) do
        if type(key) == "string" and type(a) == "table" and a.key == key then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local a = class.abilities[key]
        local list = { a.id }
        for _, id in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
            list[#list + 1] = id
        end
        rankIDs[key], cd[key] = {}, tonumber(a.cooldown) or (a.cooldown == nil and 0) or nil
        if cd[key] == nil then
            engine[key] = engineCooldown(key)
        end
        -- computed: a raw function (a stand-in's), or the engine's (its field in `funcs`, read through __index: the
        -- boot state's answer above)
        computed[key] = cd[key] == nil or (type(rawget(a, "funcs")) == "table" and a.funcs.cooldown ~= nil) or nil
        for _, id in ipairs(list) do
            if type(id) == "number" then
                keyOf[id] = keyOf[id] or key
                table.insert(rankIDs[key], id)
            end
        end
        -- an item's use spell (L481), by item: the kit's positive IDs (its `copy`; an item's own `id` is negative) in
        -- `items` order, the first for an item past them (a ranked consumable: each item its own rank's spell)
        local uses = {}
        for _, id in ipairs(rankIDs[key]) do
            if id > 0 then
                uses[#uses + 1] = id
            end
        end
        for i, id in ipairs(type(a.items) == "table" and a.items or { rawget(a, "item") }) do
            if type(id) == "number" and not itemOf[id] then
                itemOf[id], useOf[id] = key, uses[i] or uses[1]
            end
        end
    end
    -- a computed cooldown: the engine's, capped at the log's least spacing between two of the key's casts (wowsims
    -- did cast it that soon); the spacing alone when the engine cannot say; none of either: no cooldown
    local lastAt = {}
    for _, e in ipairs(p.ev) do
        local key = e.kind == "casting" and (e.id and keyOf[e.id] or (e.item and itemOf[e.item]))
        if key and cd[key] == nil then
            if lastAt[key] then
                spacing[key] = math.min(spacing[key] or math.huge, e.t - lastAt[key])
            end
            lastAt[key] = e.t
        end
    end
    for _, key in ipairs(keys) do
        local e, sp = engine[key], spacing[key]
        cd[key] = cd[key] or (e and sp and math.min(e, sp)) or e or sp or 0
    end
    -- a shared category (o.shared: { [key] = partner key or keys }): a cast puts every member on its cooldown, the
    -- client answering it on every member's ranks (as the worlds' resolve does)
    local shared = {}
    for _, key in ipairs(keys) do
        local partners = o.shared and o.shared[key]
        if partners then
            local ids, list = {}, type(partners) == "table" and partners or { partners }
            for _, id in ipairs(rankIDs[key]) do
                ids[#ids + 1] = id
            end
            for _, k in ipairs(list) do
                for _, id in ipairs(rankIDs[k] or {}) do
                    ids[#ids + 1] = id
                end
            end
            shared[key] = { keys = list, ids = ids }
        end
    end
    local stealthy = {} -- the auras IsStealthed answers for (`isStealthed`), every rank
    -- a snapshot: reading a computed field (a function `duration`) can add keys to class.auras, and a table that grows
    -- under pairs skips entries (GAP AT: Rend's ranks were dropped)
    local auras = {}
    for _, a in pairs(class.auras) do
        auras[#auras + 1] = a
    end
    for _, a in ipairs(auras) do
        if type(a) == "table" and type(a.id) == "number" and a.isStealthed == true then
            stealthy[a.id] = true
            for _, id in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
                stealthy[id] = true
            end
        end
        if type(a) == "table" and type(a.id) == "number" and type(a.duration) == "number" then
            dur[a.id] = dur[a.id] or a.duration
            for _, id in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
                if type(id) == "number" then
                    dur[id] = dur[id] or a.duration
                end
            end
        end
    end
    for i, id in ipairs(o.forms or {}) do
        form[id] = i
        for _, r in ipairs(rankIDs[keyOf[id]] or {}) do -- every rank of the form ability (a log may open with a higher rank)
            form[r] = form[r] or i
        end
    end
    local hidden, procs, totems = o.hidden or {}, o.procs or {}, o.totems or {}
    -- the event's ability key, or nil (unmapped, or a proc)
    local function keyFor(e)
        if e.id and (procs[e.id] or procs[e.id .. ":" .. (e.tag or 0)]) then
            return nil
        end
        return e.id and keyOf[e.id] or (e.item and itemOf[e.item])
    end
    -- a spell outcome's school (unit-registry spec §6.1 row 6): the log's (L2343: a proc's too, so it cannot pass as a
    -- white swing), else the content's declared one; a miss is school 1 (fact 2)
    local SCHOOL = H.Hekili.SCHOOL or {}
    local function schoolOf(e)
        local key = e.id and keyFor(e)
        local a = key and class.abilities[key]
        return e.act == "WOUND" and (e.school or a and SCHOOL[a.school]) or 1
    end
    -- world times: log time + pull, each line after the earlier ones of its timestamp; the opening state at 0
    -- a tagged aura whose spell ID also logs untagged on that unit is another wowsims aura sharing the ID (a stacking
    -- counter beside a buff; the example in tools/wowsims/specs/paladin_protection.lua): not the client's aura of that
    -- ID, so its lines are dropped; a tag alone (an External's -1, a weapon's 1) stays the aura. Limit: any tag is
    -- dropped once an untagged line exists, -1 and 1 included (the example's is 1, so no tag can be spared); an External's
    -- copy of an aura we also carry would be lost (none in the checked-in logs)
    local plain = {}
    for _, e in ipairs(p.ev) do
        if e.kind == "aura" and not e.tag then
            plain[e.unit .. ":" .. e.id] = true
        end
    end
    local kept = {}
    for _, e in ipairs(p.ev) do
        if not ((e.kind == "aura" or e.kind == "stacks") and e.tag and plain[e.unit .. ":" .. e.id]) then
            kept[#kept + 1] = e
        end
    end
    p.ev = kept
    local seq = {}
    for _, e in ipairs(p.ev) do
        local n = (seq[e.t] or 0) + 1
        seq[e.t] = n
        e.wt = e.initial and 0 or R.pull + e.t + n * M.EPS
        assert(e.initial or e.t > 0.1 - R.pull, "the log starts before the replay's prepull read: raise o.pull")
    end
    -- each completed cast's logged cost (its Casting line's, same spell and tag): an on-next-swing strike's free cast
    -- queues it, its paid one lands
    local castOf = {}
    for _, e in ipairs(p.ev) do
        if e.kind == "casting" and e.id then
            castOf[e.id .. ":" .. (e.tag or 0)] = e
        elseif e.kind == "completed" and e.id then
            local c = castOf[e.id .. ":" .. (e.tag or 0)]
            e.paid, e.casting = c and (c.cost or 0), c
        end
    end
    -- R53: a free one followed in its timestamp, before the next cast, by its queue aura's fade (it landed) and another
    -- of our auras' fade (the one that made it free; Guardian's log 60.95: Clearcasting's free Maul) is read as its paid
    -- landing (`landed`, both lines)
    for i, e in ipairs(p.ev) do
        local key = e.kind == "completed" and e.paid == 0 and keyFor(e)
        if key and class.abilities[key].onNextSwing then
            local own, other = false, false
            for j = i + 1, #p.ev do
                local f = p.ev[j]
                if f.t ~= e.t or f.kind == "casting" or f.kind == "completed" then
                    break
                elseif f.kind == "aura" and f.unit == "player" and f.verb == "faded" then
                    own, other = own or f.id == e.id, other or f.id ~= e.id
                end
            end
            e.landed = own and other
            e.casting.landed = e.landed
        end
    end
    -- a queue aura's fade (our aura on an on-next-swing strike's ID) with no landing of that strike in its timestamp
    -- (a paid cast, or an R53 free landing): the rage no longer covered it at the swing and it fell off (`falloff`).
    -- Assumption (no capture, ledger probe): the client clears IsCurrentSpell there, as wowsims's queue aura fades
    -- and the loop harness unqueues (behaviours.lua)
    for i, e in ipairs(p.ev) do
        local key = e.kind == "aura" and e.unit == "player" and e.verb == "faded" and keyFor(e)
        if key and class.abilities[key].onNextSwing then
            local landed = false
            for _, step in ipairs({ -1, 1 }) do
                local j = i + step
                while not landed and p.ev[j] and p.ev[j].t == e.t do
                    local f = p.ev[j]
                    landed = f.kind == "completed" and keyFor(f) == key and ((f.paid or 0) > 0 or f.landed)
                    j = j + step
                end
            end
            e.falloff = not landed and key or nil
        end
    end
    -- a free cast of an on-next-swing strike is read as its queueing press only if its queue aura (our aura gained on
    -- its ID) comes before its next cast: a free landing fails here instead of lowering the agreement
    for i, e in ipairs(p.ev) do
        local key = e.kind == "completed" and e.paid == 0 and not e.landed and keyFor(e)
        if key and class.abilities[key].onNextSwing then
            for j = i + 1, #p.ev do
                local f = p.ev[j]
                if f.id == e.id and f.kind == "aura" and f.unit == "player" and f.verb ~= "faded" then
                    break
                end
                assert(
                    not (f.id == e.id and f.kind == "completed"),
                    ("the free %s at %s queues no aura"):format(key, e.t)
                )
            end
        end
    end
    -- the duration the client is shown at each application (UNIT_AURA's): its run when its next line is a natural
    -- fade (the real duration: combo-point or talent scaled), the declared duration when a fade is a removal (one of
    -- our Casting or Completed cast lines earlier in the fade's timestamp, a white swing's "Completed cast {OtherID: 3}"
    -- included: a recast, consume or cancel), else the declared (apply)
    local castAt
    for _, e in ipairs(p.ev) do
        if e.kind == "casting" or e.kind == "completed" then
            castAt = e.t
        elseif e.kind == "aura" and e.verb == "faded" then
            e.removed = castAt == e.t
        end
    end
    local nextOf = {}
    for i = #p.ev, 1, -1 do
        local e = p.ev[i]
        if e.kind == "aura" then
            local k = e.unit .. ":" .. e.id
            local nx = nextOf[k]
            if e.verb ~= "faded" and nx and nx.verb == "faded" then
                local run = nx.wt - e.wt
                e.d = nx.removed and dur[e.id] and math.max(dur[e.id], run) or run
            end
            nextOf[k] = e
        end
    end
    -- a channel's end (an ability the kit declares `channeled`): its aura's next fade on either unit before its next
    -- cast (wowsims's channel is a dot whose aura fades at the end or at a clip), else its declared length (`cast`)
    -- shortcut: a function `channeled` or `cast` reads as none (a no-fade, missed channel ends at its declared `cast`, else 0); the engine's
    -- own `cast` answer was tried and rejected (a missed channel reads 0 length and decisions got worse), so do not upgrade to it
    local chans, natural = {}, {} -- the channels that ran (a fade), and each spell's longest run in the log
    for i, e in ipairs(p.ev) do
        local key = e.kind == "completed" and e.id and keyFor(e)
        local a = key and class.abilities[key]
        if a and rawget(a, "channeled") == true then
            local fade
            for j = i + 1, #p.ev do
                local f = p.ev[j]
                if f.id == e.id and (f.kind == "completed" or (f.kind == "aura" and f.verb == "faded")) then
                    fade = f.kind == "aura" and f.wt or nil
                    break
                end
            end
            e.chanEnd = fade or e.wt + (tonumber(rawget(a, "cast")) or 0)
            e.chanFull = e.chanEnd
            if fade then
                chans[#chans + 1] = e
                natural[e.id] = math.max(natural[e.id] or 0, fade - e.wt)
            end
        end
    end
    -- the client's channel (UnitChannelInfo) runs its full length: a clip only stops it (L2142, Wrack's 2nd-tick clip)
    -- shortcut: the full length is the spell's longest run in the log (wowsims's hasted natural end); a log mixing
    -- lengths (a haste change, Missile Barrage's half) would read its shorter natural ends as clips: none do at a4bb
    for _, e in ipairs(chans) do
        e.chanFull = math.max(e.chanEnd, e.wt + natural[e.id])
    end
    -- a rank key (an ability's `rank`, L2234: a variant that casts one lower rank) scores a logged cast of its own `id`
    -- as itself; the world's effects (cooldowns, the client's answers) stay its original's (keyOf)
    local own = {}
    for _, key in ipairs(keys) do
        local a = class.abilities[key]
        if rawget(a, "rank") and type(a.id) == "number" then
            own[a.id] = key
        end
    end
    -- wowsims's casts (procs out): the decisions just before their Casting lines, sorted
    R.decisions, R.casts = {}, {}
    local presses = {} -- R.casts less the strikes' landings (R.next)
    for _, e in ipairs(p.ev) do
        if e.kind == "casting" and keyFor(e) then
            local d = { t = e.wt - M.EPS / 2, key = own[e.id] or keyFor(e), gcd = e.cast > 0 or e.gcd > 0 }
            R.casts[#R.casts + 1] = d
            -- a move-only cast (the kit's `movesOnly`: a move step Hekili never recommends) is the world's cast only
            local a = class.abilities[d.key]
            if not a.movesOnly then
                R.decisions[#R.decisions + 1] = d
            end
            -- an on-next-swing strike's paid cast is its swing's landing, not a press (its free cast queued it): not a
            -- next cast for the agreement
            if not (a.movesOnly or a.onNextSwing and ((e.cost or 0) > 0 or e.landed)) then
                presses[#presses + 1] = d
            else
                d.landing = true -- no press (a swing's landing or a move-only cast): excuses no flip either (loop.flips)
            end
        end
    end
    -- o.reacted ({ [auraID] = seconds }: the APL's includeReactionTime reads of our auras, the request's reaction time):
    -- wowsims cannot see such an aura until it has been up that long while our client shows it at once, so an on-GCD
    -- decision inside the window after its gain is scored as of just before the gain (`at`: loop.replay's sample time)
    local reacted = o.reacted or {}
    for _, g in ipairs(next(reacted) and p.ev or {}) do
        if g.kind == "aura" and g.unit == "player" and g.verb == "gained" and reacted[g.id] then
            for _, d in ipairs(R.decisions) do
                -- less two log grains (0.01 s each, both lines rounded): a cast logged 0.09 s on may have waited 0.1 s
                if d.gcd and d.t > g.wt and d.t - g.wt < reacted[g.id] - 0.02 then
                    d.at = math.min(d.at or d.t, g.wt - M.EPS / 2)
                end
            end
        end
    end
    table.sort(R.decisions, function(x, y)
        return x.t < y.t
    end)
    R.timing = timing.new(R, p.ev, keyFor, cd, M.POWER) -- each decision's ready class (timing.lua)
    -- the main hand's period: the first two main-hand swings
    local last
    for _, e in ipairs(p.ev) do
        if e.kind == "hit" and e.what == "swing" and e.hand == 1 then
            if last then
                R.speed = R.speed or (math.floor((e.t - last) * 1000 + 0.5) / 1000)
                break
            end
            last = e.t
        end
    end
    R.speed = o.speed or R.speed
    -- the main hand's damage (L2343): the log's plain white hits, rounded outward, as the world's weapon (UnitDamage),
    -- for a single-wield log with at least M.MIN_HITS of them; else the content's. shortcut: the landed amounts (after
    -- the mob's armor and our buffs) stand for the client's UnitDamage, so the swing amount band takes the log's own
    -- landings. A dual-wield log keeps the content's: the replay world has no off hand (its UnitDamage reads 0-0) and
    -- the content's main hand also passed off-hand rows; read both hands from the log in L2394 (1.2.1)
    local plain, dual = 0, false
    for _, e in ipairs(p.ev) do
        if e.kind == "hit" and e.what == "swing" and e.hand == 2 then
            dual = true
        elseif e.kind == "hit" and e.what == "swing" and e.hand == 1 and e.plain then
            plain = plain + 1
            R.hitMin, R.hitMax = math.min(R.hitMin or e.amount, e.amount), math.max(R.hitMax or e.amount, e.amount)
        end
    end
    if dual or plain < M.MIN_HITS then
        R.hitMin, R.hitMax = nil, nil
    end
    -- R18: the ranged hand, when the content has a ranged auto attack and the log shoots it
    for _, a in pairs(H.Hekili.Class.abilities) do
        if a.rangedSwing then
            R.shootSpell = a.id
        end
    end
    local gaps, prev, best = {}, nil, nil
    for _, e in ipairs(p.ev) do
        if e.kind == "completed" and e.other == M.RANGED_AUTO then
            if prev then
                local g = math.floor((e.t - prev) * 100 + 0.5) / 100
                gaps[g] = (gaps[g] or 0) + 1
                if not best or gaps[g] > gaps[best] or gaps[g] == gaps[best] and g > best then
                    best = g
                end
            end
            prev = e.t
        end
    end
    R.rangedSpeed = R.shootSpell and best or nil
    -- the mob: health crosses 20% exactly at the execute phase's start (the damage before it is 80%)
    local before, start = 0, R.pull + (1 - M.TAIL) * R.duration
    for _, e in ipairs(p.ev) do
        if e.kind == "hit" and e.wt < start then
            before = before + e.amount
        end
    end
    R.mobHealth = math.floor(before / (1 - M.TAIL)) + 1
    local start0
    start0, R.maxOf = M.pools(p.ev)

    -- the class's declared casting-share auras (a regen entry with a `share`): their ticks are not the unboosted rate
    local shares, spirits, Class = {}, {}, H.Hekili.Class
    local function answer(sh) -- a rank's value: the booted character's answer (its talents set at boot)
        if type(sh) == "function" then
            local env = getfenv(sh)
            setfenv(sh, H.Hekili.State)
            local ok, v = pcall(sh)
            setfenv(sh, env)
            sh = assert(ok and tonumber(v), "replay: a casting share's function raised or answered no number")
        end
        return sh
    end
    for _, rs in pairs(Class.resources or {}) do
        for _, m in ipairs(rs.state and rs.state.regenMult or {}) do
            local a, sh = m.aura and Class.auras[m.aura], answer(m.share)
            if a and a.id and sh then
                shares[a.id] = sh
            elseif a and a.id and m.spirit then
                spirits[a.id] = true
            end
        end
    end
    local mana = Class.resources and Class.resources.mana
    local fsr = mana and mana.state and mana.state.meta and mana.state.meta.fsr
    R.manaShare = fsr and answer(fsr.share) or 0 -- the static casting share (talents by rank)
    R.manaIdle, R.manaCasting, R.manaNoIdle = M.manaRegen(p.ev, shares, spirits)
    -- the player auras the log gains, and the casting ticks each was up at (L2345: an `mp5` aura of the content's fsr is
    -- inside the modal casting tick only if it was up then). shortcut: up at most casting ticks stands for up at the
    -- modal one's; count the modal tick's own when an aura is up near half of them
    R.gained, R.upTicks, R.castTicks = {}, {}, 0
    local on = {}
    for _, e in ipairs(p.ev) do
        if e.kind == "aura" and e.unit == "player" then
            on[e.id] = e.verb ~= "faded" or nil
            R.gained[e.id] = R.gained[e.id] or on[e.id]
        elseif e.kind == "power" and e.name == "mana" and e.other == M.MANA_REGEN and e.tag == 1 then
            R.castTicks = R.castTicks + 1
            for id in pairs(on) do
                R.upTicks[id] = (R.upTicks[id] or 0) + 1
            end
        end
    end

    local ci = 1
    --- wowsims's next cast strictly after world time `t` (its key), or false; `t` only grows within a world.
    function R.next(t)
        while presses[ci] and presses[ci].t <= t do
            ci = ci + 1
        end
        return presses[ci] and presses[ci].key or false
    end

    --- The world of the log (loop.run's factory: `wo` the loop's knobs, `seed` the world's generator, `TH` the run's
    --- truth instance: it answers a computed cooldown at each cast; nil: the boot value).
    function R.world(wo, seed, TH)
        ci = 1
        local TS = TH and TH.Hekili.State
        -- the key's cooldown at its cast: a computed one as TH answers it, reset to its now, capped at the log's spacing
        -- where the boot value was (a raw function's; the boot value stands in when TH cannot say). shortcut: TH's
        -- belief as of its last cycle (the decision's, just before the cast), not the world's entity; read the world
        -- when a gate needs a cooldown on a state the belief does not see. The world follows the graded instance's
        -- belief, so a cooldown that depends on an aura hidden in the live-auras-none arm would read differently
        -- there; none today (Faerie Fire 6.000 x6, Shifting Power 7.500 x9; Berserk and Elemental Mastery windows
        -- never hit).
        local function cooldownOf(key)
            if not (TS and computed[key]) then
                return cd[key]
            end
            TS.reset("Primary", true) -- Update leaves its last prediction (loop.lua's press does the same)
            local ok, v = pcall(readCooldown, TS, key)
            v = ok and tonumber(v)
            if not v then
                return cd[key]
            end
            local sp = spacing[key]
            return sp and math.min(v, sp) or v
        end
        local W = world.new(seed)
        local w = wo.weapons and wo.weapons[1] or { 1, 2, R.speed or 2 }
        local us = W.add(entities.new({
            guid = "Player-1",
            level = wo.level,
            weapons = {
                {
                    R.hitMin and math.floor(R.hitMin) or w[1],
                    R.hitMax and math.ceil(R.hitMax) or w[2],
                    R.speed or w[3],
                },
            },
            powerMax = wo.max,
            pt = wo.pt,
            res = wo.res,
            -- shortcut: the content's bags and stats as the world starts; the log's reagents are not read, and nothing
            -- spends them here; read them when a replay gate needs them. The pet's power follows its log lines (apply).
            bags = wo.bags,
            pet = wo.pet,
            stats = o.stats or wo.stats, -- o.stats: the log's character's (a replay-only Spirit, L2382)
            ranged = R.rangedSpeed and { 1, 2, R.rangedSpeed } or nil, -- R18: UnitRangedDamage's speed
        }))
        us.power = start0[us.pt] or wo.power or 0
        us.power0 = us.power
        for pt, r in pairs(us.res) do
            if start0[pt] then
                r.cur, us.res0[pt] = start0[pt], start0[pt]
            end
        end
        for pt, m in pairs(R.maxOf) do -- the log's pools: the client's UnitPowerMax (the loop's powerMax knob)
            if pt == us.pt then
                us.powerMax = m
            elseif us.res[pt] then
                us.res[pt].max = m
            else
                us.res[pt] = { cur = start0[pt] or m, max = m }
                us.res0[pt] = us.res[pt].cur
            end
        end
        us.lastSwing, us.landAt = { 0, 0 }, { 0, 0 }
        local mob = W.add(entities.new({
            guid = "Creature-1" .. (wo.tag or ""),
            kind = "mob",
            level = R.targetLevel or wo.level,
            health = R.mobHealth,
            creatureType = R.creatureType or wo.creatureType,
        }))
        mob.target, us.target = us, mob
        local env = W.add(entities.new({ guid = "Other-replay", level = wo.level })) -- the execute phase's source
        for pt, rate in pairs(wo.regen or {}) do -- the client's rate reads only: the log's after-values are the truth
            W.rates[pt] = rate
        end
        for pt, f in pairs(wo.fsr or {}) do
            W.fsr[pt] = f
        end
        if R.manaIdle then -- the log's own mana regen wins over the content's: { spirit part, mp5 part } (W.fsr)
            -- the content's `mp5` auras (no share or spirit part) that the log gains stay in the world's fsr, the client's
            -- read following them; the logged casting rate holds the mp5 of those up at most casting ticks, so the rate
            -- without those is the part A (L2345: a short buff, Mana Tide's 13 s, is not in it); so do its Spirit auras,
            -- which that rate is without (M.manaRegen)
            local auras, without, idle = nil, R.manaCasting, R.manaIdle
            -- a log with no not-casting line (every tick inside the five-second rule) under a static share c: its
            -- casting rate is M + c x S, S the character's spirit regen (6.25 + Spirit / 8 for every class, wowsims
            -- mana.go:76), so the client's not-casting read is M + S (else the casting rate stands for both)
            local stats = o.stats or wo.stats
            local spirit = stats and stats[5]
            if R.manaNoIdle and R.manaShare > 0 and spirit then
                local S = 6.25 + spirit / 8
                assert(
                    R.manaCasting >= R.manaShare * S - 1e-6,
                    "replay: the casting rate is below c x the Spirit's regen"
                )
                idle = R.manaCasting + (1 - R.manaShare) * S
            end
            for id, x in pairs(wo.fsr and wo.fsr[0] and wo.fsr[0].auras or {}) do
                if (x.mp5 or x.spirit) and not x.share and R.gained[id] then
                    auras = auras or {}
                    auras[id] = x
                    if x.mp5 and 2 * (R.upTicks[id] or 0) > R.castTicks then
                        without = without - x.mp5
                    end
                end
            end
            W.rates[0] = 0
            W.fsr[0] = { idle - R.manaCasting, math.max(0, without), share = R.manaShare, auras = auras }
        end
        local function show(dst, id, a) -- an aura change the client sees (not a hidden one)
            if not hidden[id] then
                W.emit({
                    kind = "aura",
                    dst = dst,
                    aura = id,
                    stacks = a and a.stacks or 0,
                    expires = a and a.expires or 0,
                    duration = a and a.duration or 0,
                })
            end
        end
        local function stealthed() -- IsStealthed: any stealth aura of ours up
            for id in pairs(us.auras) do
                if stealthy[id] then
                    return true
                end
            end
            return false
        end
        local function apply(e)
            local T = W.t
            local key = (e.kind == "completed" or (e.kind == "casting" and e.id and e.cast > 0)) and keyFor(e)
            -- a cooldown ends at its cast's log timestamp plus the cooldown, as wowsims's does, not at the line's place
            -- within the timestamp (M.EPS each): else the next cast's decision, line 1 of its timestamp, still reads it
            -- running (the ready-time ruling, timing.lua)
            local c = key and e.kind == "completed" and cooldownOf(key) or 0 -- a hard cast's start uses none
            local cdk = c > 0 and c - (T - (R.pull + e.t)) or 0
            -- the GCD likewise: else a GCD cast on a late line of its timestamp ends after the next cast's GCD rise (an
            -- earlier line of its own timestamp) and clears the client's GCD flag inside that GCD
            local gcdk = (e.gcd or 0) > 0 and e.gcd - (T - (R.pull + e.t)) or nil
            if e.falloff then -- a strike fell off at its swing: no longer queued (the aura itself goes on below)
                W.emit({ kind = "unqueue", src = us, spell = e.id, ids = rankIDs[e.falloff] })
            end
            if key and not e.id then -- an item: its cooldown, and its use spell's success when the kit names one (L481)
                if c > 0 then
                    us.cdUntil[key] = T + cdk
                end
                -- an item in a category: the client answers its cooldown (C_Item.GetItemCooldown) and holds each other
                -- member for the category's cooldown, a longer running one never shortened (truth and client alike)
                -- shortcut: an item without a category (a consumable) still reads ready (0, 0), as before lane gear-1b;
                -- answer it too with its own re-floor cause
                if c > 0 and itemGroups[key] then
                    W.itemUse(us, key, itemGroups[key], cdk, T - (R.pull + e.t))
                end
                local use = useOf[e.item]
                if use and e.kind == "completed" then
                    W.emit({ kind = "cast", src = us, dst = mob, spell = use })
                end
            elseif e.kind == "completed" and e.other == M.RANGED_AUTO and R.rangedSpeed then -- R18: the ranged auto attack
                W.emit({ kind = "cast", src = us, dst = mob, spell = R.shootSpell, auto = true }) -- no press (loop.lua)
            elseif not key and e.kind == "completed" and e.item then -- an unmapped item's use: still our cast
                W.emit({ kind = "cast", src = us, dst = mob, spell = M.UNMAPPED_SPELL })
            elseif key and e.kind == "casting" then -- a hard cast's start: its cast bar, the GCD from now
                W.emit({
                    kind = "castStart",
                    src = us,
                    spell = e.id,
                    ends = T + e.cast,
                    gcd = gcdk,
                })
            elseif
                key
                and e.kind == "completed"
                and class.abilities[key].onNextSwing
                and e.paid == 0
                and not e.landed
            then
                -- wowsims's free cast of an on-next-swing strike is its queueing press (the Tag varies by spell: Heroic
                -- Strike's is Tag 1, Maul's untagged): IsCurrentSpell, no cast event
                W.emit({ kind = "queue", src = us, spell = e.id, ids = rankIDs[key] })
            elseif key then
                if class.abilities[key].onNextSwing then -- its paid cast is its swing's strike: no longer queued
                    W.emit({ kind = "unqueue", src = us, spell = e.id, ids = rankIDs[key] })
                end
                local sh = shared[key]
                W.emit({
                    kind = "cast",
                    src = us,
                    dst = mob,
                    spell = e.id,
                    ids = sh and sh.ids or rankIDs[key],
                    cd = cdk,
                    gcd = (e.cast or 0) == 0 and gcdk or nil,
                    order = 1,
                    hard = (e.cast or 0) > 0 or nil,
                    chanEnds = e.chanFull,
                    -- a queued strike is the main hand's swing: the client's PLAYER_SWING in its success's frame
                    swing = class.abilities[key].onNextSwing and R.speed or nil,
                    shows = 1, -- Enum.PowerType.Rage: a swing's gain, no tick
                })
                if e.chanEnd then
                    W.at(e.chanEnd, function()
                        W.emit({ kind = "channelStop", src = us, spell = e.id })
                    end)
                end
                if c > 0 then
                    us.cdUntil[key] = T + cdk
                    for _, k in ipairs(sh and sh.keys or {}) do
                        us.cdUntil[k] = T + cdk
                    end
                end
                local tt = totems[key]
                if tt then
                    -- after the cast's own spend, the log's next line: between the two, a spell that needs the totem
                    -- would answer usable on the mana this cast has just used
                    W.at(T + 2 * M.EPS, function()
                        W.summonTotem(us, tt[1], tt[2], e.id)
                    end)
                end
            elseif e.kind == "move" then
                W.moveTo(us, e.distance)
            elseif e.kind == "power" then
                local pt = M.POWER[e.name]
                if pt and (pt == us.pt or us.res[pt]) then
                    local delta = e.to - W.res(us, pt)
                    if delta ~= 0 then
                        W.emit({
                            kind = "gain",
                            src = us,
                            pt = pt ~= us.pt and pt or nil,
                            rage = delta > 0 and delta or nil,
                            cost = delta < 0 and -delta or nil,
                            refund = e.other == M.REFUND or nil,
                        })
                    end
                end
            elseif e.kind == "petPower" then -- our pet's logged after-value (no modelled regen: the log's is the truth)
                local p = us.pet
                if p and M.POWER[e.name] == p.pt then
                    W.petGain(us, e.to - p.power)
                end
            elseif e.kind == "aura" and form[e.id] and e.unit == "player" then
                if e.verb ~= "faded" then
                    W.setForm(us, form[e.id])
                elseif us.form == form[e.id] then
                    W.setForm(us, 0)
                end
            elseif e.kind == "aura" and (dur[e.id] or hidden[e.id]) then
                local dst = e.unit == "target" and mob or us
                local was = stealthy[e.id] and dst == us and stealthed()
                if e.verb == "faded" then
                    dst.auras[e.id] = nil
                    show(dst, e.id, nil)
                else
                    local d = e.d or dur[e.id] or 3600 -- a refresh re-reports its new expiry; a fade is a removal
                    local cur = dst.auras[e.id]
                    local a = { stacks = cur and cur.stacks or 1, expires = T + d, duration = d }
                    dst.auras[e.id] = a
                    show(dst, e.id, a)
                end
                if stealthy[e.id] and dst == us and stealthed() ~= was then -- IsStealthed flips: UPDATE_STEALTH
                    W.emit({ kind = "stealthed", on = not was })
                end
            elseif e.kind == "stacks" and e.to > 0 then
                local dst = e.unit == "target" and mob or us
                local a = dst.auras[e.id]
                if a then
                    a.stacks = e.to
                    show(dst, e.id, a)
                end
            elseif e.kind == "taken" then -- the target's swing on us (UNIT_COMBAT player); the log's swings carry the haste
                us.health = us.health + e.amount -- our health stays as it was: the world's wound takes it back off
                local ev = { kind = "swing", src = mob, dst = us, hand = 1, act = e.act, flag = e.flag, school = 1 }
                ev.amount = e.amount
                W.emit(ev)
            elseif e.kind == "hit" then
                local amount = math.min(e.amount, math.max(0, mob.health - 1)) -- the mob never dies
                if e.act ~= "WOUND" then
                    us.avoidAt[e.act] = T
                end
                if e.what == "swing" then
                    us.lastSwing[e.hand] = T
                    local sw = W.emit({
                        kind = "swing",
                        src = us,
                        dst = mob,
                        hand = e.hand,
                        act = e.act,
                        flag = e.flag,
                        amount = amount,
                        school = 1,
                        speed = R.speed,
                        ours = true,
                    })
                    W.at(T + M.LAND[e.hand], function() -- its outcome a landing lag later; rage at the swing
                        W.emit({
                            kind = "land",
                            src = us,
                            dst = mob,
                            hand = e.hand,
                            act = e.act,
                            flag = e.flag,
                            amount = amount,
                            school = 1,
                            swing = sw,
                        })
                    end)
                else
                    W.emit({
                        kind = e.what,
                        src = us,
                        dst = mob,
                        act = e.act,
                        flag = e.flag,
                        amount = amount,
                        school = schoolOf(e),
                    })
                end
            end
        end
        -- a Completed line carries its Casting line's cast time and GCD
        local lastCast = {}
        for _, e in ipairs(p.ev) do
            local id = tostring(e.id or ("item" .. tostring(e.item))) .. ":" .. (e.tag or 0)
            if e.kind == "casting" then
                lastCast[id] = e
            elseif e.kind == "completed" and lastCast[id] then
                e.cast, e.gcd = lastCast[id].cast, lastCast[id].gcd
            end
            W.at(e.wt, function()
                apply(e)
            end)
        end
        if o.distance then
            W.at(0, function()
                W.moveTo(us, o.distance)
            end)
        end
        W.at(0.1, function() -- out of combat: the caches and the target (after the opening state at 0)
            W.emit({ kind = "prepull" })
        end)
        W.at(R.pull, function()
            W.emit({ kind = "pull" })
        end)
        W.at(start, function() -- the execute phase: the mob at 20% (another source's wound, not ours)
            local floor20 = math.floor(M.TAIL * mob.healthMax)
            if mob.health > floor20 then
                W.emit({
                    kind = "spell",
                    src = env,
                    dst = mob,
                    act = "WOUND",
                    flag = "",
                    amount = mob.health - floor20,
                    school = 1,
                })
            end
        end)
        W.at(R.pull + R.duration, function()
            for _, e in ipairs(W.ents) do
                e.stopped = true
            end
            W.emit({ kind = "stop" })
        end)
        W.stopAt, W.after = R.pull + R.duration, 0
        W.logStep = M.STEP -- a GCD's end (its cast's printed time plus the GCD) up to a step past the next cast's rise
        return W
    end

    return R
end

return M
