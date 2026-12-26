-- tests/Forever/helpers/wowsims.lua (wowsims packs plan, docs/superpowers/plans/2026-10-19-wowsims-packs.md, Task 3):
-- a class world's content (tests/Forever/helpers/<class>_world.lua) as a wowsims replay's and as a leveling
-- bracket's, and the two gates. `content`: the build's talents from the log header (cut to a level's points, the
-- dominant tree first), ranks above the level unknown (learn_<class>.lua, the DB2's), the abilities the world's kit
-- lacks, requirement overrides; `gate`: the replay gate (decision-point on-GCD agreement >= a floor, the engine's
-- health); `live`: the leveling gate (the pack driving the loop's own world never idles `n` GCDs while a known on-GCD
-- ability is usable, no error). Data: wowsims/forever (MIT, https://github.com/wowsims/forever).
local assert = require("luassert")
local ab = require("Game.harness.ab")
local util = require("luassert.util")
local loop = require("Game.harness.loop")
local replay = require("Game.harness.replay")
local pack_gate = require("Forever.helpers.pack_gate")
local timing = require("Game.harness.timing")

local M = {}

M.DIR = "tests/Forever/wowsims/"

local function slurp(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

--- The checked-in log of spec `spec`.
function M.log(spec)
    return slurp(M.DIR .. spec .. ".log")
end

--- The log header of spec `spec` (replay.parse's).
function M.header(spec)
    return replay.parse(M.log(spec)).header
end

-- wowsims's Race enum names whose client token (UnitRace's second return) is not the name without "Race".
M.RACE = { RaceUndead = "Scourge" }

--- The client race token of spec `spec`'s character (its checked-in request's `race`, e.g. "RaceOrc" -> "Orc").
function M.race(spec)
    local req = require("dkjson").decode(slurp(M.DIR .. spec .. ".json"))
    local race = req.raid.parties[1].players[1].race
    return M.RACE[race] or (race:gsub("^Race", ""))
end

--- The creature type of spec `spec`'s target (its checked-in request's first target's `mobType`, e.g.
--- "MobTypeUndead" -> "undead": `target.creature_type`'s key; "MobTypeUnknown" -> "unknown").
function M.creatureType(spec)
    local req = require("dkjson").decode(slurp(M.DIR .. spec .. ".json"))
    local t = req.encounter and req.encounter.targets and req.encounter.targets[1]
    return t and t.mobType and t.mobType:gsub("^MobType", ""):lower() or nil
end

--- Our yards from the target at the start in spec `spec`'s checked-in request (`distanceFromTarget`; wowsims's 0 when
--- unset).
function M.distance(spec)
    local req = require("dkjson").decode(slurp(M.DIR .. spec .. ".json"))
    return req.raid.parties[1].players[1].distanceFromTarget or 0
end

--- The learn levels of class `token` ({ [spellID] = level }). With `spec`, the ranks above the one spec's log casts of
--- each ability are unknown (`M.logRanks`): the world knows the ranks its log's character knew.
function M.learn(token, spec)
    local learn = dofile(M.DIR .. "learn_" .. token:lower() .. ".lua")
    return spec and M.logRanks(token, M.log(spec), learn) or learn
end

local sets = {}
local function abilities(token) -- the class's ability set (every race's racials: engine.abilitySet), once a class
    if not sets[token] then
        sets[token] = require("Forever.helpers.engine").abilitySet(token).abilities
    end
    return sets[token]
end
local function racials(token, race) -- the keys of race `race`'s abilities for class `token`, sorted
    local out = {}
    for key, r in pairs(require("Forever.helpers.engine").abilitySet(token, race).racial) do
        if r == race then
            out[#out + 1] = key
        end
    end
    table.sort(out)
    return out
end
local function rankIDs(token, key)
    local a = assert(abilities(token)[key], "no ability " .. key)
    local out = { a.id }
    for _, id in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
        out[#out + 1] = id
    end
    return out
end

-- Ability keys whose id/copy list is not a rank ladder (data): Slam lists Improved Slam's replacement IDs after its
-- ranks, and the log casts the base rank for either.
M.NOT_A_LADDER = { slam = true }

--- `learn` ({ [spellID] = level }) with every rank above the highest one log `text` casts of its ability set to level 61
--- (unknown at any level): wowsims's oracle character may know only trainer ranks (a4bb: Shadow Bolt 11661, not the
--- book's 25307), and a world that knows a higher rank prices and picks it, not the one the log cast. An ability the
--- log never casts keeps every rank; ranks are the ability's id then copies, lowest first.
function M.logRanks(token, text, learn)
    local cast = {}
    for _, e in ipairs(replay.parse(text).ev) do
        if e.kind == "casting" and e.id then
            cast[e.id] = true
        end
    end
    local set, skip = abilities(token), {}
    for key in pairs(M.NOT_A_LADDER) do
        skip[set[key] or false] = true -- by ability: aliases of the key share it
    end
    for key, a in pairs(set) do
        local ids, top = rankIDs(token, key), 0
        if skip[a] then -- its list is not rank order: leave every id known
            ids = {}
        end
        for i, id in ipairs(ids) do
            if cast[id] then
                top = i
            end
        end
        for i = top + 1, top > 0 and #ids or 0 do
            learn[ids[i]] = 61
        end
    end
    return learn
end

-- wowsims's ItemSlot order (proto/common.proto: Head 0 ... Ranged 16) as client inventory slots; 0 not equipped here:
-- the weapons (the world owns weapon facts). The trinkets are worn (lane gear-1b: an on-use one is recommended and
-- its use answers its cooldown, replay.lua; no trinket effect is modelled)
M.SLOT = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 0, 0, 18 }

--- The request's gear of spec `spec` as headless `items` ({ [slot] = { itemID } }: no name, an uncached item), minus
--- the pieces of each set in `skips` ({ [set key] = { piece IDs } }; default the recipe's `oracleSkips`, R35: sets the
--- oracle's pin silently skipped, so the replay world matches its log; loops and live worlds never read it).
function M.gear(spec, skips)
    if skips == nil then
        local ok, recipe = pcall(dofile, "tools/wowsims/specs/" .. spec .. ".lua")
        skips = ok and recipe.oracleSkips or {}
    end
    local drop = {}
    for _, ids in pairs(skips) do
        for _, id in ipairs(ids) do
            drop[id] = true
        end
    end
    local req = require("dkjson").decode(slurp(M.DIR .. spec .. ".json"))
    local out = {}
    for i, it in ipairs(req.raid.parties[1].players[1].equipment.items) do
        local slot = M.SLOT[i]
        if slot and slot > 0 and type(it.id) == "number" and not drop[it.id] then
            out[slot] = { it.id }
        end
    end
    return out
end

--- Content `base` (a class world's: character, usable, resolve, uptime, gain, WORLD, OBSERVE) as pack `o.pack`'s at
--- `o.level` [60]. `o.talents` ({ { id, rank, tree } }: the build's; default the world's) are cut to the level's points
--- (one a level from 10), the dominant tree first, each talent's spell known; `o.learn` ({ [spellID] = level }) drops
--- ranks above the level (an ID it lacks counts as level 1); `o.kit` adds abilities the world's kit lacks (usable on
--- cost); `o.requires` ({ [key] = fn(W, e) -> ok, why }) replaces an ability's requirement in the usability answers
--- (it then owns the stance check too); `o.race` (a race token: `M.race(spec)`) boots the character as that race, its
--- racials known from their learn level (like `o.kit`'s). The world's mob is the character's level. `o.gear` (`M.gear`'s: { [slot] = { itemID } }) is worn
--- besides the world's own items (its weapons win a slot).
function M.content(base, o)
    local level = o.level or 60
    if o.race then
        local kit = {}
        for _, key in ipairs(o.kit or {}) do
            kit[#kit + 1] = key
        end
        for _, key in ipairs(racials(base.character().class, o.race)) do
            kit[#kit + 1] = key
        end
        o = setmetatable({ kit = kit }, { __index = o })
    end
    local C = setmetatable({ PACK = o.pack or base.PACK }, { __index = base })
    C.WORLD = setmetatable({ level = level }, { __index = base.WORLD })
    local learn = o.learn or {}
    local function learned(id)
        return type(id) ~= "number" or (learn[id] or 1) <= level
    end
    function C.character()
        local c = {}
        for k, v in pairs(base.character()) do
            c[k] = v
        end
        c.level, c.race = level, o.race or c.race
        if o.gear then
            local items = {}
            for slot, item in pairs(c.items or {}) do
                items[slot] = item
            end
            for slot, item in pairs(o.gear) do
                items[slot] = items[slot] or item -- the world's own (its weapons) first
            end
            c.items = items
        end
        local known = {}
        for _, id in ipairs(c.known) do
            if learned(id) then
                known[#known + 1] = id
            end
        end
        for _, key in ipairs(o.kit or {}) do
            for _, id in ipairs(rankIDs(c.class, key)) do
                if learned(id) then
                    known[#known + 1] = id
                end
            end
        end
        if o.talents then
            local points, per = math.max(0, level - 9), {}
            for _, t in ipairs(o.talents) do
                per[t[3]] = (per[t[3]] or 0) + t[2]
            end
            local dom, most = 1, -1
            for tree, n in pairs(per) do
                if n > most or (n == most and tree < dom) then
                    dom, most = tree, n
                end
            end
            local order = {}
            for _, t in ipairs(o.talents) do
                if t[3] == dom then
                    order[#order + 1] = t
                end
            end
            for _, t in ipairs(o.talents) do
                if t[3] ~= dom then
                    order[#order + 1] = t
                end
            end
            local talents = {}
            for _, t in ipairs(order) do
                local r = math.min(t[2], points)
                if r <= 0 then
                    break
                end
                talents[t[1]], points = r, points - r
                known[#known + 1] = t[1]
            end
            c.talents = talents
        end
        c.known = known
        return c
    end
    function C.usable(H)
        local token = base.character().class
        local over, out, seen = {}, {}, {}
        for key in pairs(o.requires or {}) do
            for _, id in ipairs(rankIDs(token, key)) do
                over[id] = key
            end
        end
        for _, row in ipairs(base.usable(H)) do
            if not over[row[1]] then
                out[#out + 1], seen[row[1]] = row, true
            end
        end
        local function answer(key, req)
            local cost = H.Hekili.State.action[key].cost or 0
            return function(W, e, power)
                local ok = not req or req(W, e)
                return ok and power >= cost, ok and power < cost
            end
        end
        for key, req in pairs(o.requires or {}) do
            for _, id in ipairs(rankIDs(token, key)) do
                out[#out + 1] = { id, answer(key, req) }
            end
        end
        for _, key in ipairs(o.kit or {}) do
            if not (o.requires and o.requires[key]) then
                for _, id in ipairs(rankIDs(token, key)) do
                    if not seen[id] then
                        out[#out + 1] = { id, answer(key) }
                    end
                end
            end
        end
        table.sort(out, function(x, y)
            return x[1] < y[1]
        end)
        return out
    end
    C.WORLD.character = C.character -- the world's pull script reads the build (scenarios.lua o.script)
    return C
end

--- Content `C` as the replay character of spec `spec`'s log: its power's maximum the log's (replay.pools), the pool
--- the world and the client's UnitPowerMax read too, so percent costs are priced on it at boot; it wears the request's
--- trinkets (slots 13 and 14, where C wears none: the log's uses of them are decisions, lane gear-1b).
function M.logged(C, spec)
    local _, maxOf = replay.pools(replay.parse(M.log(spec)).ev)
    local gear = M.gear(spec)
    return setmetatable({
        character = function()
            local c = C.character()
            local p, m = c.power, maxOf[c.power and c.power.type]
            if m then
                c.power = { type = p.type, token = p.token, value = p.value, max = m }
            end
            local items = {}
            for slot, item in pairs(c.items or {}) do
                items[slot] = item
            end
            items[13], items[14] = items[13] or gear[13], items[14] or gear[14]
            c.items = items
            return c
        end,
    }, { __index = C })
end

--- replay.new's options for content `C` on spec `spec` (the gate's: the character's forms, the request's creature
--- type and distance, C.SHARED), over knobs `o`.
function M.replayOptions(C, spec, o)
    return setmetatable({
        forms = C.character().forms,
        creatureType = M.creatureType(spec),
        distance = M.distance(spec),
        shared = C.SHARED,
        reacted = M.reacted(spec),
    }, { __index = o or {} })
end

--- replay.new's `reacted` for spec `spec`: { [auraID] = the request's reaction time in s } for every auraIsActive
--- read of our own aura with includeReactionTime in the request's APL.
function M.reacted(spec)
    local req = require("dkjson").decode(slurp(M.DIR .. spec .. ".json"))
    local player = req.raid.parties[1].players[1]
    local out, s = {}, (player.reactionTimeMs or 0) / 1000
    local function walk(t)
        local v = t.auraIsActive
        if type(v) == "table" and v.includeReactionTime and not v.sourceUnit and v.auraId and v.auraId.spellId then
            out[v.auraId.spellId] = s
        end
        for _, x in pairs(t) do
            if type(x) == "table" then
                walk(x)
            end
        end
    end
    walk(player.rotation or {})
    return out
end

-- The request's first-player knob `name` (milliseconds, at any depth: reactionTimeMs, a class option's queueDelay) in
-- seconds; 0 when unset (wowsims's proto default).
local function knob(spec, name)
    local function find(t)
        for k, v in pairs(t) do
            if k == name then
                return v
            elseif type(v) == "table" then
                local x = find(v)
                if x then
                    return x
                end
            end
        end
    end
    local req = require("dkjson").decode(slurp(M.DIR .. spec .. ".json"))
    return (find(req.raid.parties[1].players[1]) or 0) / 1000
end

M.FIXTURES = "tests/Forever/fixtures/"

-- The ready-time floors per spec (docs/superpowers/specs/2026-10-16-headless-recommendation-loop.md §12): { median |b|
-- of the real (outside-tolerance) on-GCD decisions, rounded up to 0.01 s; their count }, from the first clean run
-- (forever-readytime, 2026-10-21), only ever lowered, except that re-pins re-set to the measurement (R6). Balance's, Feral's, Warrior Protection's and Combat's medians rose
-- in review round 1 from the metric alone (the cost class from the crossing; the on-GCD-only walk); behaviour unchanged.
-- Oracle refresh (sim pin e2842f0a78 + documented patches, 2026-11-02, R12): Feral, Paladin Protection and
-- Retribution, Assassination, Combat, Enhancement, Demonology, Destruction, Fury and Warrior Protection re-set to their
-- measured { median, real } (4bd02bde0 reverted; with 68dee8fa5 reverted too every line is the same), so the move is
-- the oracle's. Was: Feral { 0.43, 4 }, Paladin Protection { 0.54, 12 },
-- Retribution { 0, 0 }, Assassination { 0.16, 15 }, Combat { 0.22, 11 }, Enhancement { 0.96, 3 }, Demonology
-- { 0.20, 1 }, Destruction { 0.40, 17 }, Fury { 0.44, 35 }, Warrior Protection { 0.50, 5 }.
M.READY = {
    -- 17 -> 22 re-pin e2842f0a78: the new log's 79 decisions (42 Wraths, was 28 of 55); 17 of the 22 Wrath, cost class
    -- (the mana floor); median 0.260, the same after owner R20a (Innervate low-mana only), so 0.71 -> 0.26 (R6);
    -- kept on task #3 (gear-aware): median 0.260, 22 real (the three moved Wrath rows, the wrath -> insect_swarm
    -- misses, were never, not real)
    -- { 0.26, 22 } -> { 0.27, 22 } (Lane R2 Mage, PROPOSED: the calibration skips the two intervals holding Serenity
    -- Field's edges; at share 1 its spirit multiplier has no part to scale, so the EMA learns its gain one interval
    -- later each way: 17 real, median 0.270; lane-r2-dh's Reflection by rank (c 0.5) models the window, re-check there)
    -- { 0.26, 22 } -> { 0.35, 22 } (flicker-085 P1, L755 / ruling L960: a mana pool with no tick seen pads nothing, so
    -- the waits count down with the clock and run less late): real 17 -> 7 (late 7), the median of the ones left
    -- 0.260 -> 0.350
    -- integ/0.8.5-w2 merge (lane-r2-mage + lane-r2-dh + flicker-085), measured on the merged tree: real 1 (late 1),
    -- median 0.230, so integ's accepted { 0.27, 22 } holds and stays
    -- { 0.27, 22 } -> { 0.00, 0 } (R6) re-pin ab0f00e4fc -> a4bb3482df (rp-dru, with the cast-rank price): 95 on-GCD,
    -- real 0; the 8 never rows are the replay's 8 misses (wowsims_druid_spec)
    druid_balance = { 0.00, 0 },
    -- 0.26 -> 0.43: 0.26 rested on the Innervate miscalibration that ran the mana belief ~31 high before the 107.74 s
    -- Shifting Power; with regen correct the floor (lo) reaches the cost ~0.4 s after the truth (gap BQ); owner ruling
    -- 2026-10-26
    -- { 0.25, 7 } -> { 0.50, 5 }: gap AS's reversed order (Rake dodged at 75.24 now undoes Rake): 76.24 timed, and
    -- the 91.74 / 95.24 late rows (0.22 / 0.25 s) fall inside the cost absorption; the five left have the larger median
    -- (controller ruling 2026-11-03 overnight, pending owner review)
    -- { 0.50, 5 } -> { 0.50, 9 } re-pin e2842f0a78 (adaptive list, 82 on-GCD decisions): median 0.500, 9 real (early 2,
    -- late 7); top shifting_power 4 (max 0.50: a not-ready flag's CD_PROBE push, shared), rake 2, rip 2 (energy is
    -- secret: the belief's lo under the truth at the cost)
    -- { 0.50, 9 } -> { 0.35, 10 } on the 0.7 floors run (integ/0.7 5deb101c4; R6): the never rows of the
    -- old log are gone (CN8's cooldown countdown, pin-2 export: not separated) but cost rows rake 25.14 and
    -- shifting_power 111.89 (0.47 / 0.45, the belief's lo under the truth) are now late; 10 real (early 2, late 8), median 0.350
    -- { 0.35, 10 } -> { 0.40, 10 } (CN8 I1, R6: a probe stands until the game says ready): decision 12, shifting_power
    -- at 11.75, the model's end short of the flag's, reads 0.500 late (0.350 while the probe counted down); real 10
    -- (early 2, late 8), median 0.400
    -- { 0.40, 10 } -> { 0.45, 9 } (R6, cause Faerie Fire 1.0 s Cat GCD (pin Cat Form passive 3025; owner in game, Rake
    -- shown ~0.5 s late)): shifting_power 41.88 late 0.25 -> in:grain leaves the real set, decision 4 (rake at 2.0)
    -- -0.4 -> -1.0 early (wowsims's slack after the 1 s GCD); real 9 (early 2, late 7), median 0.450
    -- { 0.45, 9 } -> { 0.49, 9 } (Lane R2 Mage, PROPOSED: the calibration skips the 22.5-39.7 s interval holding
    -- Innervate's end; the estimate at shifting_power 111.89 is truer (+0.9 over the log, was +1.7) but the lower band
    -- 0.8 under, so that floor-driven row reads 0.04 s later): real 9, median 0.490
    -- { 0.45, 9 } -> { 0.50, 9 } (flicker-085 P1, L755 / L960: no tick pad on a pool with no tick seen): real 9 -> 6
    -- (early 2, late 4), the median of the ones left 0.450 -> 0.500. Part of the gain comes through a harness-only path:
    -- in game UNIT_POWER_FREQUENT sets energy's last_tick, so P1 reaches only Feral's mana there; the replay's energy
    -- pool sits at last_tick 0 (review M5; harness follow-up: the world fires the energy power event)
    -- integ/0.8.5-w2 merge (lane-r2-mage + lane-r2-dh + flicker-085), measured on the merged tree: real 6 (early 2,
    -- late 4), median 0.500: flicker's accepted { 0.50, 9 }
    -- { 0.50, 9 } -> { 0.12, 4 } (repin-druid-09 round 5, replay-fncd-09 fa9cb8a64: Shifting Power's 7.5 s computed
    -- cooldown read at each cast, L1320): shifting_power 37.63 late 0.50 -> in:grain, the 164.88 never row and its
    -- 167.63 Faerie Fire (early 1.63) in grain; real 4 (early 1, late 3), median 0.118
    -- { 0.12, 4 } -> { 0.12, 3 } (0.9 batch, regen-read-09 89d1613b5: an equal out-of-combat energy read no longer
    -- reopens the closed band, L1341; bisected: green at d5186a639, red with regen-read-09 alone merged on it):
    -- shred at 4.75 late 0.234 -> in:grain; real 3 (early 1, late 2), median 0.118
    -- { 0.12, 3 } -> { 0.14, 4 } (re-pin e4ef929e54 -> ab0f00e4fc: wowsims #1087's flat list on the new log): real 4
    -- (early 1, late 3), median 0.134: rake 2.00 early 1.00 (wowsims's slack after the 1 s GCD, as before), shred 13.79
    -- late 0.07 and 163.63 late 0.134 (cost edges a poll late), shifting_power 75.64 late 0.53 (mana 686.6 against
    -- the 684 cost: the belief's mana near cost, shared, the old 150.13 row's class)
    -- { 0.14, 4 } -> { 0.38, 6 } (R6) re-pin ab0f00e4fc -> a4bb3482df (rp-dru, the new log): real 6 (early 2, late 4),
    -- median 0.380: rake 2.00 early 1.00 and 55.38 early 0.38 (wowsims's slack: after the 1 s GCD, and its cast on its
    -- next white swing with Rake down from 55.00); shred 17.79 late 0.07 and ferocious_bite 69.14 late 0.055 (cost
    -- edges a poll late, the belief's energy 0.4 / 1.6 under the truth); shifting_power 36.00 late 1.00 (the belief's
    -- mana near cost, shared: the usable pin at 36.00 sets est to the 684 cost and lo 118 under it, one second of
    -- Innervate's regen, so lo pays it a second later; the old 75.64 row's class); rip 78.14 late 0.77 (energy 8
    -- under the truth: two 4-energy ticks of 27784, the Wildheart / Feralheart set proc 450608's energy over 5 s off a
    -- white swing, a random proc not modelled, owner L1397)
    -- { 0.38, 6 } -> { 0.38, 5 } (FLOOR-1, cause L2172: the replay parses the log's boosted regen lines, so its mana
    -- follows Innervate): shifting_power 36.00 late 1.00 -> in:grain and the 44.00 never row in grain; real 5 (early
    -- 2, late 3), median 0.380
    -- { 0.38, 5 } -> { 0.80, 6 } re-pin a4bb3482df -> 09ff1b358c (DRU-110, the new log's fight; the pack moves only by
    -- the off-GCD Dark Rune line): real 6 (early 1, late 5), median 0.800: rake 2.00 early 1.00 (as before); shred
    -- 17.75 late 0.09 and 52.75 late 0.10 (cost edges a poll late); shifting_power 135.50 late 0.82 (measured per poll,
    -- DRU-B: the band holds the truth, lo 15.3 under it pays the 684 later at 23.6 a second: the belief's mana near cost,
    -- shared, by design) and 68.25 late 1.45 (lo 33.6, est 21.4 under the truth at 68.20: the est's 21 is carried from
    -- the Innervate window, where the 37.25 Shifting Power succeeds over a band closed at 683.99 by the 37.20 short
    -- answer (taken one EPS before the log's same-stamp tick) and the band stays closed under the truth after the
    -- spend; the same at a4bb's 36.00 cast: the old 36.00 row's class, ledger candidate; at the band's normal width the
    -- row reads about 0.6-0.8 late: still real (count 6), median 0.70-0.80, so the ceiling does not rest on it); rip
    -- 152.00 late 0.80 (energy 9.1 under the truth: two 4-energy ticks of the Wildheart proc 27784 from 149.40, not
    -- modelled, owner L1397, the old 78.14 row's class)
    -- { 0.80, 6 } -> { 0.80, 7 } re-pin 09ff1b358c -> 4348258107 (DRU-120; pack and play unchanged, agreement 0.934 and
    -- on-GCD 0.966 as the base): the 4348 log's energy comes in stretch lines (upstream e592b30a0e) that carry their
    -- 0.1 s grid exactly (from -0.973135), where the 09ff log stamped each tick at centiseconds (-0.97): the replay's
    -- ticks, so every truth crossing, are 3.135 ms earlier (stamp precision at least; whether the sim's tick moved too
    -- is not read). The 124.75 Rake (shown 0.18 late in both) has lag 0.020 -> 0.023135, past the cost window (b + lag
    -- <= G7 + TICK + EDGE = 0.201): in:cost -> late. Median unchanged then; since cf6c96f27 (the Faerie Fire mayT skip)
    -- the median reads 0.790 and two Shifting Power rows (135.50, 169.25) moved (DRU-120 review M4); the ceiling holds
    druid_feral = { 0.80, 7 },
    -- { 0.54, 41 } -> { 2.50, 10 } (lane 14, replay world fix): a GCD now ends at its cast's log time plus the GCD (a
    -- late line of its timestamp ended it after the next GCD's rise, clearing the client's flag), so the 11 early
    -- GCD-chain rows are in grain; the 10 left are the late ones, so the median rises by the metric alone
    -- { 2.50, 10 } -> { 1.76, 55 } (re-pin e5a9cd2a2d, floors step): 55 late GCD-chain rows (median 1.751): with no rage from hits
    -- yet (CN7) Lacerate/Primal Bite show a GCD after wowsims casts them (24 lacerate -> primal_bite replay misses); the median falls (1.751 measured; a ceiling rounds up)
    -- 2.50 -> 1.75, the count rises by the same cause (not by the metric)
    -- { 1.76, 55 } -> { 2.50, 50 } re-pin e5a9cd2a2d -> e4ef929e54 (the new log; CN7 waiver extended, L1319): real 50 (all
    -- late), median 2.500: the re-pinned list spends 15 rage every GCD and the belief cannot see the rage from hits
    -- taken (~83% of the log's), so Lacerate / Primal Bite show late or never (49 never rows; repin-druid-09-5)
    -- { 2.50, 50 } -> { 0.00, 0 } (replay-form-ranks): the replay now enters Bear Form from wowsims's rank-2 log aura (9634), so
    -- the usability ladder pins rage and the 50 late rows are in grain; the 2 misses are never rows (0.2 s early exit)
    -- { 0.00, 0 } -> { 2.50, 1 } (R6) re-pin ab0f00e4fc -> a4bb3482df (rp-dru, Hybrid talents): lacerate 53.42 late
    -- 2.50, cost class, the belief's rage 22.8 under the truth: the log's rage was 0.27 before a same-instant white
    -- swing's 22.5 (53.42, its Lacerate the same stamp), which the belief has not credited at the cast; the next swing
    -- (2.5 s) pays it (why that swing's rage never reaches the belief before the press: not traced)
    -- { 2.50, 1 } -> { 0.00, 0 } (hs-forecast@9e7f86749, L2199; Fable 1.0.2 review ruling B3): the measurement; Maul is
    -- paid at its swing and the replay unqueues a strike whose queue aura falls off (604e5d9df), so Maul is pressed and
    -- Lacerate 53.42 is in cost. That row rests on the L2204 assumption (the client clears the queued flag at the
    -- fall-off; no capture proves it): if the probe says the client keeps the flag, the row comes back
    druid_guardian = { 0.00, 0 }, -- was 0.540, 41 (was 40): the world's parry haste (decision 63) and the tie hand-back
    -- re-pin 8b-2 (controller ruling, round 3): move-reached weave strikes show at the decision to walk (the Auto Shot that
    -- opens the weave window); wowsims logs the cast at arrival; the offset is the walk time, which Hekili does not model
    -- (owner rule: no movement in Hekili or the belief) and which is the lead a player needs to start walking. Every new
    -- real row is a weave strike shown early (the replay now feeds wowsims's OtherID 4 Auto Shots, so the weave runs).
    -- { 0.14, 9 } -> { 0.14, 10 } (Task 5): row 91.49 mongoose_bite now late 0.14 s, a cost decision with the belief's
    -- lo 1.9 mana under truth (the lo lag, gaps BQ/BT, G7); the base row rested on the replay artifact (belief 5.5
    -- mana over truth); owner-approved 2026-10-30.
    -- { 0.14, 10 } -> { 0.19, 6 } (Task 12): the replay world priced Strider Kick at 0.0581 of its 5000-mana pool (116
    -- under Resourcefulness), now of the class file's base 1720 (39.6, wowsims's log); count 10 -> 6, p90 0.36 -> 0.19, the
    -- median of the smaller set 0.14 -> 0.19 (the three 0.14 strider_kick rows and the 3.23 / 1.45 s cost rows gone, the
    -- 100.24 and 126.89 rows now 0.19 / 0.27); owner standing approval 2026-10-30. The median's rise to 0.19 is a
    -- smaller set (the rows above gone), not slower recommendations: p90 fell 0.36 -> 0.19, on-GCD .976 -> 1.000
    -- 0.19, 6 -> 0.20, 5 (gap CE; one fight, the log's seed; owner standing approval 2026-10-30): the whole-number read
    -- gone, Hunter's Mark leaves the real set (late 0.19 -> in the cost window), so the median of the 5 left is their 0.20
    -- { 0.20, 5 } -> { 0.63, 11 } (re-pin 8b-2, the weave cause above): six strike rows early (-0.39 to -1.59)
    -- { 0.63, 11 } -> { 0.39, 10 } re-pin e2842f0a78 (Task 19, the new log, R51): the weave cause above
    -- { 0.39, 10 } -> { 0.29, 22 } re-pin e5a9cd2a2d (0.7 floors): the new weave's strikes: 22 real, all early (strider_kick 10 max
    -- 2.34, wing_clip 6 max 2.80, immolation_trap 3): the walk the replay cannot forecast (triage Case 1) and the weave's omitted
    -- `wait` rows #2/#3 (CN19, second translator lane); the median fell as the set grew
    -- { 0.29, 22 } -> { 0.41, 23 } re-pin e5a9cd2a2d -> e4ef929e54 (R6, the flipped log: Pre-BiS weave gear, Arcanite
    -- Reaper 3.8 s, same talents and list): the same classes re-timed, all early (strider_kick slack 10, wing_clip
    -- aura 4 + slack 1, mongoose_bite aura 2 + slack 3, immolation_trap 2, strider_kick aura 1): the walk the replay
    -- cannot forecast and the omitted weave waits (CN19); the largest fell 2.80 -> 1.39, the middle rose
    -- { 0.41, 23 } -> { 0.54, 22 } re-pin e4ef929e54 -> ab0f00e4fc (R6; the flipped log: +elixir 9179, the new gear): the
    -- same walk classes re-timed, all early (strider_kick 11 max 0.67, mongoose_bite 6 max 2.64, wing_clip 3 max 1.17;
    -- aura 13 + slack 22): the walk the replay cannot forecast and the omitted weave waits (CN19); the median rose
    -- { 0.54, 22 } -> { 0.96, 27 } re-pin a4bb3482df -> 09ff1b358c (HUN H2, upstream rotation: the weave build dropped
    -- Strider Kick, so Wing Clip fills every melee GCD): the same walk class, all early, now on Wing Clip (17: aura 9,
    -- slack 8; strider_kick 5 -> 0): the move arm shows the strike when the weave fits, wowsims walks after its Auto Shot
    -- (log 109.12-111.73: stands at 13.19 yd, shoots 110.00-110.44, walks 110.61, Wing Clip at 111.73; ours 2.53 s early)
    -- { 0.96, 27 } -> { 0.97, 26 } re-pin 09ff1b358c -> 4348258107 (HUN-120, R6; the pack as at 09ff1b358c, the log
    -- moved with upstream's core changes): the same walk class, all early (wing_clip 15 max 2.38, immolation_trap 5,
    -- mongoose_bite 5, hunters_mark 1 at 98.23 early 0.23; aura 13, slack 23), one row fewer and the median 0.01 up;
    -- untraced per row
    -- { 0.97, 26 } -> { 0.89, 20 } (re-pin 4348258107 -> f93a490633, REPIN-135-HUNTER-ROGUE, R6): another fight from the first reaction roll on; the same
    -- walk class, all early (wing_clip 12 max 2.38, immolation_trap 4, mongoose_bite 4 max 3.33)
    hunter_survival = { 0.89, 20 },
    -- wowsims's non-weave builds (owner 2026-11-12, ledger L661): first measurement (fixtures recorded once). Turrets:
    -- Serpent Sting early (the cast-anchored dot) and Arcane Shot cost rows; Survival Melee: wing_clip 2 (max 3.10),
    -- strider_kick 1
    -- { 0.36, 4 } -> { 0.24, 5 } re-pin e5a9cd2a2d -> e4ef929e54 (R6; the hawk rotation): 5 late, 3 of them the new
    -- 189 spends at the cost crossing (summon_hawk 1, arcane_shot 2: lo 5.8-7.7 under the truth, gap BQ), Serpent Sting 2
    -- { 0.24, 5 } -> { 0.25, 1 } (re-pin ab0f00e4fc -> a4bb3482df, lane rp-small, R6, the new log; untraced per row): real 1,
    -- serpent_sting early 0.25 (the cast-anchored dot class above); the cost-class rows are now in grain
    -- { 0.25, 1 } -> { 0.07, 1 } (HUN-C, re-pin a4bb3482df -> 09ff1b358c, R6, set to the measurement on the new log):
    -- real 1, late 0.07 (the rank keys' list re-times the fight)
    -- { 0.07, 1 } -> { 0.17, 3 } (HUN-120, re-pin 09ff1b358c -> 4348258107, R6; the pack as before, the log's mana
    -- path moved with upstream's consumable rolls, wowsims_hunter_spec's floor note): real 3 (early 1, late 2):
    -- summon_hawk 125.20 late 0.07 (wowsims's first press after its queued Summon Hawk failed for mana at 123.68; the
    -- old 122.01 row's 0.07, not traced to its term), serpent_sting 142.23 early 0.23 (the cast-anchored dot class
    -- above), aimed_shot_rank1 179.31 late 0.17 (the fight's last cast at 75 mana, lo 3.7 under the truth: the cost class)
    -- { 0.17, 3 } -> { 0.07, 1 } (ORACLE-PATCH: real 0, the failed queued casts gone; the base value restored)
    -- { 0.07, 1 } -> { 0.18, 1 } (CORE-REGEN-120, L2349: the mana floor counts whole 0.1 s client steps): aimed_shot_rank1
    -- 111.05 in:cost -> late 0.13 -> 0.18 (cost class, lo-truth -2.91 -> -4.02: one step lower, the icon a poll later)
    -- { 0.18, 1 } -> { 0.08, 2 } (re-pin 4348258107 -> f93a490633, REPIN-135-HUNTER-ROGUE, R6; the re-rolled reaction range re-times the fight): summon_hawk
    -- 145.22 late 0.77 (cost: a 189 price met by 0.1 mana, lo 17.3 under the truth), aimed_shot_rank1 148.70 late 0.08
    hunter_beast_mastery_turret = { 0.08, 2 },
    -- { 0.42, 4 } -> { 0.43, 4 } (flicker-085 P1, L755 / L960: no tick pad on a mana pool with no tick seen): real
    -- 4 -> 3 (early 2, late 1), the median of the ones left 0.420 -> 0.430
    -- re-pin e5a9cd2a2d -> e4ef929e54 (R6, re-set to the measurement on the flipped logs, Pre-BiS gear): Marksmanship
    -- Turret { 0.43, 4 } -> { 0.15, 2 }, Survival Turret { 0.30, 5 } -> { 0.27, 2 }, Survival Melee { 0.41, 3 } ->
    -- { 0.23, 3 }
    -- re-pin e4ef929e54 -> ab0f00e4fc (R6; the Turret builds gain mana consumables: brilliant mana oil, elixir of greater
    -- intellect, major mana potion, 1 gear slot): Marksmanship Turret { 0.15, 2 } -> { 0.00, 0 }: the two cost-class late
    -- rows (aimed_shot 52.48 0.92, arcane_shot 84.57 0.15) are gone (more mana: the cost crossings now in:cost); the
    -- 64.57 Serpent Sting row (late 0.57, traced per tick in the fix round) was a harness gap: the worlds' Hunter knew the
    -- Guide book's rank 9 (250, 220 under Efficiency 4/5) where wowsims's casts rank 8 (202.4), so the belief's wait ran
    -- to 220; trainer-taught since (hunter_world.lua BOOK), it is in grain. Survival Turret { 0.27, 2 } holds; Survival Melee
    -- { 0.23, 3 } -> { 0.17, 5 } (new talents, gear and Immolation Trap first: mongoose_bite 3 max 0.30, wing_clip 2 max
    -- 0.16; early 2, late 3, median 0.161)
    -- { 0.00, 0 } -> { 0.12, 2 } (re-pin ab0f00e4fc -> a4bb3482df, lane rp-small, R6; cause: the new log re-times the fight,
    -- the cost crossings: untraced per row): arcane_shot 2 late (max 0.20), cost class (cost 7 rows, lo -4.3 under)
    -- { 0.12, 2 } -> { 0.00, 0 } (HUN-C, re-pin a4bb3482df -> 09ff1b358c, R6, set to the measurement): real 0
    -- { 0.00, 0 } -> { 0.16, 4 } (re-pin 4348258107 -> f93a490633, REPIN-135-HUNTER-ROGUE, R6; the re-rolled reaction range re-times the fight): 4 late, 3 of
    -- them the cost class (hunters_mark 101.27 0.16, arcane_shot 160.30 0.20, aimed_shot_rank1 172.98 0.17: a dry pool, lo 2.6
    -- to 5.6 under the truth), aimed_shot_rank1 97.05 0.07
    hunter_marksmanship_turret = { 0.16, 4 },
    -- { 0.27, 2 } -> { 0.00, 0 } (HUN-C, re-pin a4bb3482df -> 09ff1b358c, R6, set to the measurement): real 0
    -- { 0.00, 0 } -> { 0.23, 1 } (re-pin 4348258107 -> f93a490633, REPIN-135-HUNTER-ROGUE, R6): serpent_sting_rank4 93.23 early 0.23: the Sting faded at 93.03
    -- and wowsims cast after its 0.20 s reaction
    hunter_survival_turret = { 0.23, 1 },
    -- { 0.17, 5 } -> { 0.22, 2 } (re-pin ab0f00e4fc -> a4bb3482df, lane rp-small, R6, the new log; untraced per row): real 2
    -- (early 1 late 1) median 0.22, hunters_mark max 0.35 and mongoose_bite max 0.22; fewer rows, a larger median
    -- { 0.22, 2 } -> { 0.14, 4 } (re-pin 4348258107 -> f93a490633, REPIN-135-HUNTER-ROGUE, R6; Arcanum of Rapidity shortens the spells' GCD): wowsims's reaction
    -- after its walk in (immolation_trap 4.60 early 0.25, wing_clip 18.74 early 0.34, summon_hawk 38.66 late 0.10) and
    -- wing_clip 116.48 late 0.14 (cost, lo 6.8 under)
    hunter_survival_melee = { 0.14, 4 },
    -- { 0.47, 21 } -> { 0.76, 9 } re-pin e2842f0a78 (the new log): the 9 real rows late, cost class (gap BQ: lo reaches
    -- a cost after the truth), fire_blast 7 (max 0.76: the dry-mana waits on its 340)
    -- Re-pin e5a9cd2a2d -> e4ef929e54 (lane mage 0.9, R6; the new preraid gear's logs, with item-restores-09's Robe of
    -- the Archmage and mana gem restores credited, mana-09 CN22 and harness-gcd-edge-09 merged). Fixture rows the
    -- restore credit moved: the forecast's predicted offset (column a) of the rows after the first Robe / gem use
    -- 8.0 / 2.1 / 6.7 s -> 0.001 (Arcane 27.50-137.00, Frostfire 38.00-134.50: the forecast no longer waits on mana the
    -- truth has); the cost rows at a gem's own use from never to in:grain (Arcane arcane_wrath 134.00 lo-truth -911.8 ->
    -- -136.8, Frostfire fire_blast 130.50 -852.0 -> -77.0, Frost cone_of_cold 145.90 -916.7 -> -141.7); Frostfire's
    -- later cost rows follow the credited Citrine (frostfire_bolt 141.10 est-truth -32.8 -> -0.2; the scorch rows
    -- 149.10-178.30 b within 0.02 s, lo-truth within 0.6). New off-GCD rows: robe_of_the_archmage (never; the packs'
    -- new line, item-restores mapping the Robe) at its log use.
    -- Arcane { 0.76, 9 } -> { 0.22, 2 }: fire_blast 110.70 / 128.80 late 0.22, cost class (gap BQ, lo 6.7 / 6.9 under
    -- the truth at Fire Blast's 340).
    -- { 0.22, 2 } -> { 0.00, 0 } (re-pin e4ef929e54 -> ab0f00e4fc, lane repin-ab0f-mage, R6: the new preraid gear's log
    -- re-times the fight): real 0, no late row
    -- { 0.00, 0 } -> { 0.23, 2 } (re-pin ab0f00e4fc -> a4bb3482df, lane rp-small, R6; cause: the new log re-times the fight, traced
    -- to the rows): arcane_wrath 105.20 late 1.33 (cost class, lo 38.6 under the truth, est exact) and arcane_blast 175.60
    -- late 0.23 (cost class, gap BQ, lo 6.7 under); Sudden Insight (450554, 200 mana, unmodelled: owner L1397) fires at
    -- 55.01 / 69.01 / 72.01 / 89.01 / 95.51, none within 9 s of either row
    -- { 0.23, 2 } -> { 6.17, 1 } (MP-120 round 2, L2251: Sudden Insight's 200 declared on the top, `mayGain`, so the regen
    -- pin windows holding a cast are skipped and lo/est learn a hair differently): fire_blast 108.50 late 0.21 -> in:cost
    -- 0.14 (lo -6.6 -> -4.5), the row that left the real set; the one left is fire_blast 120.20 late 6.17 (lo -200.6: the
    -- +200 at 120.11, Sudden Insight's roll on the channel's last Arcane Missiles missile at 120.10 (each missile rolls:
    -- the pin's arcane_missiles.go tickSpell.Cast); the top takes it (MP-120 fix 1, `now_finish`), lo books none by owner
    -- L1397). Median of one row; the count 2 -> 1 is an improvement, not a worse row
    -- { 6.17, 1 } -> { 0.21, 2 } (CORE-REGEN-LOOPS, local LuaJIT, base integ a7ecee450 1 row 6.17; traced by tree:
    -- the whole-step floor alone reads 1 row 6.27): fire_blast 108.50 in:cost 0.14 -> late 0.21 (lo -4.5 -> -6.6, est
    -- -4.5 -> -5.0) is 0e020ec30's (a chance gain's regen window measures): with mp-120's Sudden Insight `mayGain` on
    -- every Mage cast its windows are admitted, and the one at replay 111.0 (t 1145.9: 60 over 2.1 s against the
    -- model's 61.37, pin jitter, no ranged gain in it) lowers regE 29.225 -> 29.029; 120.20 6.17 -> 6.38 (one floor
    -- step and that est). Cost class, lo under the truth. Kept after CORE-REGEN-LOOPS r3 (windows measure either way,
    -- none holding a ranged gain): that window is a fair reading, admitted either way; no Arcane row moved
    -- re-pin 4348258107 -> f93a490633 (REPIN-135-MAGE, the new log, R6): 3 rows, all the cost-crossing edge on a dry
    -- pool (gap BQ, lo 7-9 under the truth): fire_blast 86.36 0.18 and 104.30 0.16, arcane_blast 92.53 0.22
    mage_arcane = { 0.18, 3 }, -- 0.180, 3
    -- { 0.37, 31 } -> { 0.45, 10 } re-pin e2842f0a78: cost class, scorch 10; the median is gap BQ's size, but the
    -- max 2.23 s rows sit about 50 mana under the truth, past BQ's ~0.4 s (untraced: an unseen Master of Elements
    -- refund is the candidate)
    -- { 0.45, 10 } -> { 0.69, 3 }: scorch 126.20 0.25, 152.40 0.69 late, cost class on the new log's dry pool (gap BQ:
    -- lo 4.8 / 18.6 under the truth at Scorch's 150); 146.60 1.61 late (lo 73.7 under, past BQ's ~0.4 s) is untraced
    -- (traced, 0.9 measure lane: the unseen Master of Elements refund. The log's Fireball crit lands 0.83 s after the cast
    -- (143.33) and refunds 118.5 at 143.34; the belief credits no refund for it (Fire Blast's and Scorch's instant crits
    -- are credited), so at 146.60 truth 184.9 against est 121.3: Scorch waits on mana the player has);
    -- the same three before the restore credit, which moved scorch 42.00 (a 9.502 -> 0.001) and fire_blast 136.50
    -- (never -> in:grain at the Citrine's use, lo-truth -817.4 -> -42.4)
    -- { 0.69, 3 } -> { 0.25, 4 } (lane mage-mana-belief; the Mage world's spells carry the client's DB2 ranges, so a
    -- travelling cast's flight window is 35 / 24 s, not the fake's 5 yd 0.36 s): the travelling crits' Master of
    -- Elements refunds are credited (Fireball 5 and Pyroblast 2 of the log's 6 and 3; one Pyroblast DoT tick crit at
    -- log 17.33 is credited too, which the game does not refund: in that instant the old DoT's tick Crit and the new
    -- Pyroblast's direct Hit land, both school 4, and the new cast's flight ticket takes the crit row, a mis-routing;
    -- a tick's own crit runs no onCrit since lane mage-mana-belief's fix, which moves no row here). 146.60
    -- 1.61 late -> in:grain (lo-truth -73.7 -> -6.8), 152.40 0.69 -> 0.51; 172.90 / 177.50 in:cost -> 0.26 / 0.24 late
    -- (gap BQ: lo 7.7 / 4.8 under the truth at Scorch's 150; before, est sat 15-24 OVER the truth there and showed
    -- them in time); 159.40 / 166.20 stay in:cost (b 0.07 -> 0.19 / 0.16). Decisions 0.932 kept
    -- { 0.25, 4 } -> { 0.23, 6 } (re-pin e4ef929e54 -> ab0f00e4fc, lane repin-ab0f-mage, R6): the new preraid gear
    -- (wowsims #1085/#1090) wears 6 pieces of Sorcerer's Regalia (set 1671, was 3), whose 4-piece Sudden Insight
    -- restores 200 mana (450554) at random on a cast (wowsims sim/common/forever/items_sets.go:155-165): not modelled
    -- (random resource proc, owner L1397). scorch 115.80 3.52 late (lo -203.6: the proc at 115.71,
    -- 0.01 s after the Scorch crit before it) and 114.20 0.72 (lo -15.7: the belief ran ~247 under from the proc at
    -- 98.01 until the usable answer pulled lo up to Scorch's 150 at 105.70 against the truth's 161.8); 128.80, 160.70,
    -- 170.10, 174.80 0.21-0.28 the cost-crossing edge (gap BQ, lo 4.9-5.8 under). The ambiguous-crit rule (e0804ba84)
    -- moves no row (the same rows on the flip alone)
    -- { 0.23, 6 } -> { 0.25, 5 } (the harness models a full client frame per event time (L1793)): scorch 170.10 late 0.22 -> in:cost 0.17 (lo -5.3 -> -4.2), 174.80
    -- 0.28 -> 0.25 (lo -5.4 -> -4.9): the cost-crossing edge closer; one real row fewer, the median of the five up
    -- { 0.25, 5 } -> { 0.26, 7 } (RES-1, L1828 jump rule; NOJUMP scratch = base): the Scorch crit at 115.71 pays a random
    -- +200 (450554, unmodelled, owner L1397) the belief cannot see; the yes at 117.31 (top 81, cost 150) is a jump, as
    -- 139.61 (top 172, cost 364) after the 138.01 one, so their pin windows learn no regen from those gains
    -- (no-optimistic-proc-modelling); the dry-pool scorch crossings at
    -- 142.0-174.8 come 0.06-0.08 s later (lo 1-2 more under), two of them late: 7 real, median 0.260
    -- CORE-REGEN-LOOPS (local LuaJIT; base integ a7ecee450 2 rows 0.21, floor kept): the whole-step floor and r3's
    -- `mayGain` windows measured either way (Fire's raise at replay 118.4 / 139.0, lowered by jitter at 158.6-183.4
    -- before): 2 rows, 132.20 late 0.21 -> 0.27 (lo -5.9 -> -7.7, est -5.8 -> -5.4) and 160.30 0.24; 176.60 in:cost.
    -- The lower lo (traced, r4): the window admitted at 118.4 (65 over 3.2 s) raises regE 20.109 -> 20.170 and widens the
    -- spread, regL 20.109 -> 19.768: about 0.34/s over 6-7 s is the 1.9-2.4 lower lo at 118.90-132.20 (lo not diffed
    -- per poll against the old Resources). r4's lowering-only floor rate keeps it (a lowering); no Fire row moved
    -- re-pin 4348258107 -> f93a490633 (REPIN-135-MAGE, the new log, R6): 5 scorch rows of the cost edge (lo 5-7 under)
    -- but 148.43 2.11 (lo 51 under, est 48: after Master of Elements' 118.5 refund at 143.20)
    mage_fire = { 0.24, 5 }, -- 0.240, 5
    -- { 0.38, 31 } -> { 0.42, 9 } re-pin e2842f0a78: cost class (gap BQ), scorch 6 (max 1.39)
    -- { 0.42, 9 } -> { 1.51, 3 }: three late cost rows on the new log's dry pool (lo under the truth at the cost):
    -- frostfire_bolt 112.80 0.23 (lo -7.1, gap BQ), scorch 118.00 2.51 (lo -41.9 at Scorch's 150; traced, 0.9 measure
    -- lane: the unseen Master of Elements refund, 37 mana of the Frostfire Bolt crit landing 0.83 s after its cast, 116.13
    -- / 116.14, never credited: lo stays about 40 under until the usable answer), frostfire_bolt 141.10 1.51 (lo -32.8); the same three before the
    -- restore credit (only 141.10's est moved). 1.51 is the median over 3 rows; it rose because 6 rows closed (the
    -- restore credit), not because rows got worse
    -- { 1.51, 3 } -> { 0.39, 2 } (re-pin e4ef929e54 -> ab0f00e4fc, lane repin-ab0f-mage, R6: the new gear's log):
    -- frostfire_bolt 131.80 0.56 (lo -17.0, est -4.1) and 167.50 0.39 (lo -13.0, est -1.6) late, cost class (gap BQ:
    -- the regen band's lo under est after the five-second rule; traced at 131.80: the Sudden Insight deficit of 84.01
    -- was gone by 120.7)
    -- { 0.39, 2 } -> { 0.36, 4 } (the harness models a full client frame per event time (L1793)): 16 rows moved, re-recorded
    -- Cause (traced, arms-trace-2 item 3): frame model truer: exact pin at the 104.6 Scorch flip; the regen fit measures
    -- 28.0 against truth 28.6, where base's 32.2 included an uncredited Master of Elements refund (L1412/U7)
    -- { 0.36, 4 } -> { 0.34, 8 } (re-pin ab0f00e4fc -> a4bb3482df, lane rp-small, R6; cause: the new log re-times the fight;
    -- the late rows are the cost class, lo under the truth, gap BQ): frostfire_bolt 100.80 / 114.20 / 171.80 and scorch
    -- 137.00 / 144.60 / 152.20 late 0.24-0.60 (lo 8-18 under, est within 1-8), frostfire_bolt 158.70 late 4.49 (lo 86.4
    -- under the truth, est 5.6: untraced past the band; Sudden Insight 450554 fires once, 74.01, 85 s earlier)
    -- { 0.34, 8 } -> { 0.79, 6 } (re-pin 09ff1b358c -> 4348258107, lane MP-120, L2339; cause traced to the log: the oracle's
    -- mana timing moved and the pool is dry, 6 late cost rows, lo under the truth): frostfire_bolt 97.10 0.79 (lo -22.1,
    -- est -20.7; Sudden Insight 450554 +200 at 92.21, unmodelled, owner L1397), 120.90 3.56 (lo -64.2, est -63.6; the +200
    -- at 118.81, 2.1 s before) and 159.20 2.73 (lo -54.2, est -48.7; the +200 at 156.61), 133.50 2.57 (lo -42.9, est +1.5:
    -- the Mana Citrine 813 at 130.50 credited, lo stays about 40 under until the usable answer, the old 141.10 row's
    -- class), 109.00 0.34 and 154.10 0.31 (gap BQ, lo 10-11 under, est within 4). Median of 6 is 0.79 (rows: 0.31 0.34
    -- 0.79 2.57 2.73 3.56); the old log had 8 rows (median 0.34) with Sudden Insight at 73.01 / 131.51 / 134.01 / 137.01.
    -- { 0.79, 6 } -> { 0.73, 6 } (MP-120 round 2, the `mayGain` regen-window skip): 97.10 0.73, 109.00 0.31, 120.90 3.53,
    -- 133.50 3.19 (lo -47.2: the Citrine's credit window), 154.10 0.36, 159.20 3.09 (the three +200 rows' lo/est under the
    -- truth as before, only the regen learned differs by under 4 mana); the median 0.73 over the same six rows
    -- { 0.73, 6 } -> { 0.84, 6 } (CORE-REGEN-LOOPS, local LuaJIT, base integ a7ecee450 6 rows 0.73; traced by tree):
    -- the same six cost rows, each later: the whole-step floor one client step lower (97.10 0.73 -> 0.77, lo -20.2 ->
    -- -21.6) plus 0e020ec30's admitted `mayGain` window at replay 97.4 (69.5 against the model's 70.89, pin jitter:
    -- regE 15.41 -> 15.32; 0.77 -> 0.84, est -20.2 -> -20.7); 120.90 3.61 and the other +200 rows as before.
    -- CORE-REGEN-LOOPS r3 (windows measure either way, none holding a ranged gain): 97.10 stays 0.84 (that window is
    -- admitted either way); the later raises (109.0 / 135.0 / 147.6, 124.5 against 84-95: an unseen gain the size of
    -- a Master of Elements refund, as in a plain window) lift est: 133.50 3.31 -> 2.66, 154.10 0.36 -> 0.31 (est -5.6
    -- -> -1.9), 159.20 3.15 -> 2.78 (est -56.3 -> -48.7); 6 rows, median 0.84 kept
    -- CORE-REGEN-LOOPS r4 (an admitted chance window lowers the floor's rate, never raises it; traced, PTRACE): the
    -- raises at 135.0 / 147.6 no longer lift regL (14.92 -> 15.78 -> 16.00 before; now 14.92, then 15.06 from the plain
    -- window at 142.0, at or under the seeded 15.41 to the end), est unchanged; lo lower: 130.50 -1.9, 133.50 2.66 ->
    -- 2.91 (lo -44.4 -> -48.8), 154.10 0.31 -> 0.41 (lo -11.4 -> -14.3), 159.20 2.78 -> 2.85 (lo -55.6 -> -57.9);
    -- 6 rows, median 0.84 kept
    -- re-pin 4348258107 -> f93a490633 (REPIN-135-MAGE, the new log, R6): scorch 92.10 5.70 (Sudden Insight's +200 at
    -- 92.01, unmodelled per owner L1397), 94.07 2.26 and 168.07 2.52 (Master of Elements' refunds at 93.58 and 166.22), three edges
    mage_frostfire = { 0.50, 6 }, -- 0.500, 6
    -- { 0.23, 3 } -> { 0.29, 3 }: frostbolt 132.00 / 157.30 late 0.29 (cost class, lo 8.3 / 8.1 under the truth),
    -- 179.20 0.16 (slack)
    -- { 0.29, 3 } -> { 0.23, 4 } (re-pin e4ef929e54 -> ab0f00e4fc, lane repin-ab0f-mage, R6: the new gear's log):
    -- frostbolt 119.90 / 152.70 / 163.70 / 174.70 late 0.21-0.27, the cost-crossing edge (gap BQ, lo 7.4-8.6 under)
    -- { 0.23, 4 } -> { 8.52, 3 } (re-pin ab0f00e4fc -> a4bb3482df, lane rp-small, R6; cause traced): frostbolt 140.20 (cost
    -- class) and 177.10 (slack) both late 8.52 s: Sudden Insight (450554, +200 mana, owner L1397 unmodelled) fires in the
    -- log at 140.11 and 177.01 (mana 72 -> 272 / 72 -> 272, Frostbolt costs 260+), lo 204 under the truth, the belief
    -- waiting for regen to the cost; the third row is the usual cost-edge 0.07-0.16
    -- { 8.52, 3 } -> { 8.52, 2 } (FLOOR-1, cause L2172: the replay parses the log's boosted regen lines, Evocation's):
    -- frostbolt 68.50 late 0.07 (aura) -> in:grain; real 2 (the 140.20 Sudden Insight row and one cost edge)
    -- { 8.52, 2 } -> { 8.52, 3 } (CORE-REGEN-120, L2349 whole-step mana floor, 57f5e18b2; traced): frostbolt 106.55
    -- in:grain -> late 0.07 (gcd class, a cost edge): the running Frostbolt pays its 247 at 106.55, where wowsims starts
    -- the next, so the press gate reads lo after that payment: truth 258.02, base lo 247.53 (ready), whole-step lo 245.98
    -- (one 1.54 client step under est) waits 1.02 at 15.41/s; est unchanged (10.5 under truth on base too)
    -- The rows above (140.20, 177.10, 106.55) are the a4bb3482df log's. On 4348258107 (MP-120) base integ a7ecee450
    -- reads 1 row: frostbolt 121.95 late 8.10 (aura class).
    -- { 8.52, 3 } -> { 0.18, 3 } (CORE-REGEN-LOOPS, local LuaJIT, traced by tree): frostbolt 119.15 and 129.95 in:cost ->
    -- late 0.18 (cost class, lo -4.2 / -2.3 -> -5.6 / -5.2, est unchanged: the whole-step floor one step lower);
    -- 121.95 8.10 -> 8.12. 170.45 stays in:cost (0.07 -> 0.14, lo -1.8 -> -4.3, est -0.6): r3's rule leaves out the
    -- `mayGain` window holding a Mana Citrine booked at its mean (850, rolled 831), which under 0e020ec30's lowering-only
    -- rule had lowered the out-of-rule rate 13.84 -> 11.85 (est 27.3/s against the truth's 29.2/s, the row late 0.44)
    -- re-pin 4348258107 -> f93a490633 (REPIN-135-MAGE, the new log, R6): one row left, frostbolt 160.27 (the cost edge)
    mage_frost = { 0.17, 1 }, -- 0.170, 1
    -- (MAGE-AF, first measurement at 4348258107; timing_mage_arcane_fire.lua) real 2, both the cost-crossing edge on a dry
    -- pool (gap BQ, lo under the truth at Scorch's 150): scorch 124.00 late 0.26 (lo-truth -9.7, est-truth -6.7) and
    -- 158.10 late 0.23 (lo-truth -7.6, est-truth -3.6). Record: tick agreement 0.892 (on-GCD decisions 0.923)
    -- re-pin 4348258107 -> f93a490633 (REPIN-135-MAGE, the new log, R6): 7 scorch rows, the new fight waits on a dry
    -- pool for Scorch's 150 seven times (from 104 s): six the cost edge (lo 6-11 under), 104.78 1.33 (est 42 under since the
    -- restores' rolls)
    mage_arcane_fire = { 0.24, 7 }, -- 0.240, 7
    -- (MAGE-AF, the Frost Med build through the Frost pack, first measurement; timing_mage_frost_med.lua) real 6, median
    -- 0.17: frostbolt 126.65 0.20 (lo-truth -6.5), 135.55 0.17 (-6.0), 144.45 0.17 (-6.1), 153.35 0.17 (-6.2), 162.25
    -- 0.17 (-6.3): the cost-crossing edge (gap BQ); frostbolt 117.35 0.57 (aura class: Clearcasting 12536 lands at the
    -- cast's own stamp from the 117.34 hit, mana 241.9 under the 260 cost; the poll before shows Frostbolt waiting on mana,
    -- lo 242.6 at 117.30 reaching 259.5 at 117.90, the belief's Clearcasting up from the next poll, 117.50)
    -- CORE-REGEN x MAGE-AF merge (L2349): the whole-step floor reaches the frostbolt cost one client step later (b
    -- +0.05-0.10, lo -1.3); the chance-window rule (L2373) raises est toward the truth (+0.09-0.13); lo stays under the
    -- truth on every poll (integ alone had +43.6 at 76.20); was { 0.17, 6 }
    -- re-pin 4348258107 -> f93a490633 (REPIN-135-MAGE, the new log, R6): 5 frostbolt rows of the cost edge
    mage_frost_med = { 0.15, 5 }, -- 0.150, 5
    -- { 0.24, 5 } -> { 0.00, 0 } re-pin e5a9cd2a2d -> e4ef929e54 (the new log, the GCD-edge replay fix): real 0; the
    -- one late row left, judgement 154.44 (0.20 s, cost), is off the GCD
    -- { 0.00, 0 } -> { 0.27, 1 } (the harness models a full client frame per event time (L1793)): 14 rows moved, one on-GCD row late 0.27
    -- Cause (traced, arms-trace-2 item 4): frame model truer: exact pin at 82.9; rate 7.556 against truth 7.55, where
    -- base's seed band sat 0.7 under truth
    -- { 0.27, 1 } -> { 0.08, 1 } re-pin a4bb3482df (RP-PAL: the Seal of Command build, its new log): one row,
    -- holy_shock 116.40 late 0.08 (slack)
    -- { 0.08, 1 } -> { 0.14, 3 } re-pin 09ff1b358c (PAL, L2234; traced PAL-B by per-poll queue and mana prints), the oracle's
    -- new log, fixture re-recorded; three on-GCD rows: holy_shock 102.80 late 0.11: Holy Shock (292.5) waits on the belief's
    -- mana, est = lo 290.4 vs truth 292.8 (the oracle's 102.80 regen tick, +1.984, shares the cast's stamp; the belief's tick
    -- phase at a near tie); holy_strike 107.00 late 0.14: Judgement (81.9) believed 0.14 s from its cost (est 79.6, truth
    -- 83.7) stays first under Core.lua's nearCost rule (gaps.md BT), so the first on-GCD icon, Holy Strike, comes after it;
    -- consecration 123.90 early 0.20: the replay flip row (HS_FLICKER's cause, the replay's per-line clock L2268, tests/Forever/wowsims_paladin_spec.lua)
    -- { 0.14, 3 } -> { 0.15, 3 } (CORE-REGEN-120, L2349 whole-step mana floor, on the 4348258107 log): holy_shock 100.21
    -- late 0.14 -> 0.15 and 122.00 0.07 -> 0.13 (slack): Holy Shock waits on lo's crossing of its cost; lo is one 0.1 s
    -- step lower (lo-truth -1.6 -> -3.6 at ~19.8/s), so the crossing lands up to a tick later; base lo sat 0.46-0.93 over
    -- the truth after both casts (the L2349 breach). 123.90 early 0.20 unchanged
    -- { 0.15, 3 } -> { 0.13, 1 } re-pin f93a490633 (REPIN-135-PALADIN, the new log): holy_shock 91.01 late 0.13, a near tie at
    -- the cast (truth 293.9, cost 292.5)
    paladin_holy_shock = { 0.13, 1 }, -- was { 0.24, 5 } (new pack 2026-11-12, R6 first measurement: cost and slack classes)
    -- { 0.86, 7 } -> { 0.00, 0 } re-pin e2842f0a78: real 0 once Holy Shield's block hits are procs (PROT_REPLAY)
    -- { 0.00, 0 } -> { 0.43, 1 } pin move 2 on CN8 (rank 4 log, PROT_REPLAY's rank-4 procs, steady icons): one row, holy_strike
    -- late 0.43 s, cost class: lo under the truth at the cost (-208 mana, the unmodelled Shieldsworn return, gaps.md CU)
    -- { 0.43, 1 } -> { 0.32, 2 } re-pin e5a9cd2a2d -> e4ef929e54 (the new log): two holy_strike rows late, cost class:
    -- 37.90 (0.32 s, lo 5.6 under the truth) and 98.81 (0.71 s, lo 12.1 under; 16.5 mana/s outside the rule), the old
    -- 90.90 row's class re-timed (lo reaches the cost after the truth)
    -- { 0.32, 2 } -> { 3.67, 1 } (the harness models a full client frame per event time (L1793)): both holy_strike rows now in:cost (37.90 0.32 -> 0.07, lo -5.6 -> -0.4;
    -- 98.81 0.71 -> 0.07, lo -12.1 -> -0.5) and the lo-truth gaps shrink (114.81 -99 -> -71); the one real row is
    -- seal_of_fury 142.31 (gcd class), never shown before, now shown 3.67 late
    -- { 3.67, 1 } -> { 0.32, 2 } (L1793: one wowsims timestamp is one client frame): back to the pre-frame rows, 37.90
    -- holy_strike late 0.32 (lo -5.55) and 98.81 late 0.71 (lo -12.1); seal_of_fury 142.31 never again. Sampled 37.90:
    -- part 3's tree held the mana floor 10-13 over the truth from 35.5 to 37.1 (lo 12.96-18.93, truth 5.55), which let
    -- 37.90 read in:cost; now lo stays under the truth (0 -> 14.85 at 37.9, truth 18.75), so holy_strike shows late
    -- { 0.32, 2 } -> { 0.62, 3 } re-pin a4bb3482df (RP-PAL, the new log; pack unchanged): holy_strike 47.20 late 2.22
    -- (lo 116 under the truth), 64.91 0.51 (lo 8.8 under), 116.31 0.62 (lo 11.7 under), cost class: the unmodelled
    -- Shieldsworn return (gaps.md CU) and the cost-crossing edge (gap BQ)
    -- { 0.62, 3 } -> { 1.21, 4 } re-pin 4348258107 (PAL-120, the new log): 39 decisions, 4 real, all holy_strike late, cost
    -- class: 46.20 (2.22, lo 115.7 under the truth), 109.62 (0.41, lo 8.1 under), 116.82 (1.21, lo 107.5 under), 122.92
    -- (5.42, lo 100.3 under). The truth holds Shieldsworn's 105.08 returns (log mana from 1328544 at 46.12, 109.62,
    -- 116.76, 122.84) that the kit does not model (gaps.md CU, the cause of the old three rows too)
    -- { 1.21, 4 } -> { 6.28, 1 } (PAL-120 round 2, traced): the move above was a harness defect, not the kit's: the
    -- class file already returned the Shieldsworn mana at the landing (`onLand`), but paladin_world.lua's Protection
    -- character wore no shield, so `equipped.shield` read false (the world now wears the request's 18168). The other
    -- untagged 1310925 returns (46.12, 116.76, 122.84 before the rows above) are Shield Specialization's block return, now
    -- the kit's `shield_specialization` reaction (4% a block, 3 s cooldown). Mana lo-truth at the cost rows -1.4 (was
    -- -100.3). One real row left: holy_strike 154.22 late 6.28, the oracle's spell queue against our EARLY_EXIT edge.
    -- wowsims queued Holy Strike from 153.82 ("Queueing up {SpellID: 10333} to cast at 2m34.22", 153.82-154.14, its
    -- 400 ms queue), before Judgement's cooldown ended (154.13) and while Judgement (91 mana, higher in the list) was
    -- short; the truth is 90.69 at 154.22 and would cross 91 at the 154.32 tick. The belief is accurate (it puts the crossing
    -- near 154.29): Judgement believed 0.19 / 0.07 s from its cost (log 154.10 / 154.22) ends the walk (Core.lua
    -- EARLY_EXIT 0.2 s) before Holy Strike (ready 0.12 s sooner), so ours shows Judgement and Holy Strike waits a cycle:
    -- the designed edge of gaps.md BT (near a cost) and DB (the near-tie at EARLY_EXIT; Paladin Protection 154.2 in its
    -- Seen list). The same edge is the replay's one flip, 0.33/min (holy_strike > judgement > holy_strike, its ceiling
    -- in wowsims_paladin_spec.lua)
    -- { 6.28, 1 } -> { 6.38, 1 } (CORE-REGEN-120, L2349 whole-step mana floor): the same 154.22 row and cause, one step
    -- later. Base lo sat 0.57-0.90 over the truth from 153.30 to 154.10 (the L2349 breach), so Judgement (91) was believed
    -- 0.19 s off at 154.10 and headed the queue for a poll (the flip below); the whole-step lo (-0.42 under the truth)
    -- keeps Holy Strike first there, and at 154.22 believes Judgement 0.17 s off (was 0.07: lo 1.65 lower, one step at
    -- 16.5/s; the truth crosses 91 at the 154.32 tick), so Holy Strike follows it at 6.38
    paladin_protection = { 6.38, 1 }, -- 6.380, 1
    -- { 0.29, 10 } -> { 0.10, 7 } re-pin e2842f0a78 (fresh floor, Task 17: the Unsealed Wrath APL and the opener move):
    -- holy_strike 5 (max 0.10), seal_of_command 1 (0.23), seal_of_righteousness 1 (0.17)
    -- { 0.10, 7 } -> { 0.07, 2 } re-pin e5a9cd2a2d -> e4ef929e54 (the new log, the GCD-edge replay fix): real 2, cost
    -- class: seal_of_righteousness 149.65 late 0.38 (lo 6.2 under the truth), holy_strike 158.17 early 0.07
    -- { 0.07, 2 } -> { 0.10, 3 } regen-read band fix 89d1613b5 (L1341): the believed mana is exact, which moves a near tie
    -- by one tick: 79.14 judgement late 0.21 -> in:grain (lo -4.611 -> -0.565), 79.24 holy_strike in:grain -> early -0.10
    -- (lo -1.154); real 3 (early 2, late 1), median 0.10
    -- { 0.10, 3 } -> { 1.50, 1 } re-pin a4bb3482df (RP-PAL: the Unsealed Wrath build with its consumables and buffs, the
    -- new log): one row, consecration 121.00 late 1.50 (a GCD): its `mana.pct_lo>=10` at the band's lo, the truth 16.8%
    -- (710 of 4232) with the lo about 350 under it (the same pack with `mana.pct>=10` has the row in:grain). Traced
    -- (RP-PAL part 2): the lo is Demonic Rune's roll, not regen. The log's rune at 30.51 restores 1274.8; the kit books
    -- its 900-1500 range (Consumables.lua demonic_rune 1200 +/- 300), so the lo is 900 up, 374.8 under the truth, and
    -- no read narrows it before 121.0 (belief-range-is-a-range: the lo holds the truth while the roll is unknown); est
    -- and hi are 75 under and 225 over (the roll spread in mana lo, accepted shared-belief cause L2269). The class seeds'
    -- a4bb refresh moves no row
    -- { 1.50, 1 } -> { 0.40, 4 } re-pin 4348258107 (PAL-120, the new log): 63 decisions, 4 real, all early, class slack:
    -- holy_strike 66.01 (0.51) and 138.01 (0.31), consecration 97.90 (0.40), hammer_of_wrath 169.90 (0.40). The oracle
    -- queues Judgement in its 400 ms spell queue (log "Queueing up {SpellID: 20271}" 65.50-65.80, 97.51-97.81, 137.51-137.81,
    -- 169.51-169.81) and holds its rotation for it, casting the next ability 0.1 s after (the Seal of Fury row below,
    -- same cause); ours shows it from the stamp Judgement is 0.40 s off. The old consecration 121.00 late 1.50 (the
    -- Demonic Rune's roll in the mana lo) is gone: the new log's rune and potion rolls leave 124.11 in grain
    -- { 0.40, 4 } -> { 0.16, 3 } re-pin f93a490633 (REPIN-135-PALADIN, the new log): seal_of_command 28.46 early 0.16 (the
    -- swing at 28.28 changes wowsims's Echoes, it casts at its next poll); near ties of mana, lo one step under the truth:
    -- seal_of_command 168.08 late 0.13 (truth 189.19, cost 189), seal_of_righteousness 178.88 late 0.31 (180.05, cost 180)
    paladin_retribution = { 0.16, 3 }, -- 0.160, 3
    -- new pack (RP-PAL, re-pin a4bb3482df, R6 first measurement): consecration 111.02 late 0.15 (cooldown)
    -- { 0.16, 1 } -> { 0.40, 2 } re-pin 09ff1b358c (PAL-B, L2234): both rows early, shown while the oracle holds its rotation
    -- for Judgement in its 400 ms spell queue (the log's "Queueing up {SpellID: 20271}" lines; wowsims spell_queueing.go):
    -- holy_strike 66.01 early 0.51 (ours from 65.50 with Judgement 0.40 s off; the oracle queues it 65.50-65.80, casts it
    -- 65.90, then Holy Strike after the 0.1 s input delay of the Judge realism protection; the reaction-off rerun casts
    -- the same up to 90.81, its log one queue line longer at 27.20, so not includeReactionTime) and consecration 97.90 early 0.40 (ours from 97.50; the oracle
    -- re-queues Judgement at 97.51 over the Consecration it had queued, and casts both at 97.90)
    -- { 0.40, 2 } -> { 3.07, 1 } re-pin 4348258107 (PAL-120, the new log): 64 decisions, 1 real, late: seal_of_fury 170.91
    -- late 3.063 s (class gcd). The pack's line asks `mana.lo>=(seal_of_fury.cost+seal_of_righteousness.cost)` (360);
    -- the truth is 409.7 and ours lo 316.4, est 316.6 (a probe at the decision): the lo carries the Major Mana Potion roll
    -- at 123.52 (log 2237, the kit books 1350-2250, mid 1800) and the Demonic Runes at 30.50 and 151.02 (1095, 1007 in
    -- 900-1500): the accepted roll-spread cause (L2269),. The two
    -- old early rows (66.01, 97.90: Judgement queue hold) are in grain now
    -- { 3.07, 1 } -> { 3.08, 1 } (CORE-REGEN-120, L2349 whole-step mana floor): seal_of_fury 170.91 late 3.063 -> 3.073,
    -- the `mana.lo>=360` crossing one tick later (lo 1.4 lower, one step at 14.4/s; lo-truth -93.4 -> -93.5 at the decision)
    -- { 3.08, 1 } -> { 0.10, 4 } re-pin f93a490633 (REPIN-135-PALADIN, the new log; the old 170.91 row is gone):
    -- seal_of_righteousness 28.46 early 0.16 (as Retribution's); seal_of_fury 90.01 late 0.10 (its line asks 360 mana, a
    -- Judgement's refund just before); consecration 104.81 late 0.09 (`mana.pct_lo>=10` is 325.7, truth 327.1: a near tie) and
    -- 163.64 late 0.84 (the same line, truth 535.6: the mana potion's and the runes' rolls in the lo, L2269)
    paladin_retribution_sof = { 0.10, 4 }, -- 0.100 (median), 4
    -- 1.500, 36 (Priest lane, Task 14; first clean run on 30e92574+): Mind Flay's 3 s channel, the next icon ready at
    -- the GCD's end inside it (Arcane's Missiles likewise, about 0.9 s)
    -- { 1.50, 36 } -> { 0.20, 1 } (re-pin ab0f00e4fc -> a4bb3482df, lane rp-small, R6, a tighter floor; cause untraced: the
    -- new log and APL leave 84 rows timed with 1 real, mind_flay aura class late 0.20, the Mind Flay rows now in grain)
    priest_shadow = { 0.00, 0 }, -- 0.200, 1 -> 0.000, 0 at f93a490633 (0 real before it too)
    -- 30 -> 25 (fix 40): a short answer before our own energy gain shows is no rung; 0.20, 25 -> 0.15, 14 (gap CE, the
    -- fractional read) -> 0.16, 15 (gap CE; one fight, the log's seed; owner standing approval 2026-10-30): a poll whose
    -- short answer stands on the crossing now waits a whole energy, 0.10 s, the old read's wait: never ready before the
    -- client says so
    -- { 0.23, 18 } -> { 0.23, 29 } re-pin e2842f0a78 (R29's Mutilate log): cost class; 5 rows 0.45 s or less after an
    -- unseen Rogue Armor Energize 27788 (lo 9-20 under the truth, b ~1 s), the rest the floor 0.4-2.5 under the truth
    -- (b 0.16-0.33 s, gap BQ/CE: lo reaches the cost after the truth), 7 -> 15 of them with more decisions at the cost:
    -- both logs have the same build and 10 energizes; the gear changed (off hand Black Amnesty 19166 for 5267, two
    -- Darkmantle pieces swapped out, 4 remain), which moves the energy cadence (named, not traced row by row)
    -- { 0.23, 29 } -> { 0.23, 31 } R42 (the replay answers fight_remains from the log): only rows that were
    -- "never" moved, now timed
    -- (174.06 eviscerate in:reaction, 178.66 mutilate and 179.66 eviscerate late 0.16/0.20 s: the fight's last 6 s)
    -- { 0.23, 31 } -> { 0.20, 35 } (0.7 rogue lane's re-pin e5a9cd2a2d, R6; set on central-gatefix): lane-rogue e7fe801a4
    -- re-recorded the fixture on the new log (58 -> 90 decisions) but kept the old row; 35 real, all late, median 0.20:
    -- 32 cost (the belief's lo under the truth at the cost edge, gap BQ/CE; the two longest, 46.10 and 97.80 Mutilate
    -- 1.15/1.44 s, follow an unseen Rogue Armor Energize 27788 at 46.08/97.17), 3 gcd, each a cost edge landing on the
    -- GCD's end (class gcd: the later gate; no lo-truth recorded): 33.20 Eviscerate 0.23 (energy 10 -> 20 = cost over the
    -- GCD after the 32.20 Mutilate), 47.10 Eviscerate 0.71 (the same, behind the 46.08 unseen Energize), 63.60 Mutilate
    -- 1.12 (25 + Relentless Strikes 14179's 25 at 62.60 + regen = 60 = cost at the GCD's end; the belief's lo ~11 under,
    -- not traced further)
    -- 35 -> 36 (cov-rogue, follow-wowsims re-floor): the wowsims-true Relentless Strikes expected-value belief rule (25 x
    -- min(1, 4% x rank x points) on every finisher, was 25 at 5/5 and 5 points only); fixture re-recorded, 37 rows moved,
    -- most less late (lo-truth gaps shrink); median 0.200 -> 0.190, late 35 -> 36
    -- { 0.20, 36 } -> { 0.28, 36 } (flicker-085 P1, L755 / L960: no tick pad on a pool with no tick seen): real
    -- 36 -> 10 (early 1, late 9), the median of the ones left 0.190 -> 0.280. The gain comes through a harness-only
    -- path: in game UNIT_POWER_FREQUENT sets energy's last_tick, so P1 reaches only mana there; the replay's energy pool
    -- sits at last_tick 0 (review M5; harness follow-up: the world fires the energy power event)
    -- { 0.20, 14 } -> { 0.20, 13 } (0.9 batch, regen-read-09 89d1613b5: an equal out-of-combat energy read no longer
    -- reopens the closed band, L1341; bisected as druid_feral's): eviscerate at 7.00 late 0.18 -> in:cost 0.06
    -- (lo-truth -1.77 -> -0.30); real 13 (all late), median 0.200
    -- { 0.33, 13 } -> { 0.33, 14 } (the harness models a full client frame per event time (L1793)): 78 rows moved (cost class), re-recorded; one real row more
    -- { 0.33, 14 } -> { 0.38, 13 } (L1793: one wowsims timestamp is one client frame): 40 rows moved, cost class, the
    -- energy floor under the truth at the cost; e.g. 126.94 mutilate late 0.33 -> 0.38 (lo-truth -3.31 -> -3.78), 99.90
    -- eviscerate 0.46 -> 0.33; real 13 (all late), median 0.380
    -- PENDING (arms-trace-2 item 5, 68.90 mutilate in:cost -> late 0.76): belief defects at a same-instant cost crossing
    -- (pin lowers a floor the same instant proved; I.Refund trusts a short answer made before the refund), lane owed
    -- (ledger L1828)
    -- { 0.38, 13 } / { 0.44, 13 } -> { 0.46, 11 } (batch 5 integration: the frame model (L1793) and the point fact
    -- (L1832) together, fixture re-recorded): the median row 99.90 Eviscerate 0.44 -> 0.46; 155.94 Mutilate late 0.20
    -- (frames 0.47, cp-fact in:cost; lo -2.06 under the truth on both sides, so its cause is inferred: the verdict flips
    -- by timing, not traced), 126.94 0.23 -> 0.34 (frames 0.38); the rest of the moved rows are lo-truth decimals; 99
    -- on-GCD, 98 timed, 11 real (all late), median 0.460
    -- { 0.46, 11 } -> { 0.46, 10 } (batch 5 stage 3, cp-fact-4 merged, fixture re-recorded): `mayGain` keeps the unbooked
    -- Relentless roll out of the learned regen, so every changed row's est-truth is <= 0 (138.49 +0.34 -> -0.40, 178.94
    -- +2.66 -> -0.83, in:grain -> in:cost) and 155.94 Mutilate late 0.20 -> in:cost 0.18; 10 real (all late), median
    -- row 99.90 Eviscerate 0.46
    -- { 0.46, 10 } -> { 0.76, 10 } re-pin ab0f00e4fc -> a4bb3482df (RP-ROG): every real row is a Mutilate/Eviscerate cost row
    -- after an unseen random energy gain (energy secret; owner L1397: none booked): Darkmantle 4-piece 27788 +20 (5 in the
    -- new log, 2 in the old: 17.31, 138.57, 165.18, 167.38), Stormshroud 3-piece 23863 +18 (98.08, 146.57, 167.38) and
    -- Relentless Strikes below 5 points (60/80%, +25, mayGain) after the a4bb APL's 3-4 point Eviscerate with Mutilate
    -- (25.20, 38.40, 98.08, 127.88, 146.57, 161.17; 161.17 est exact, lo held after the 159.97 dodge refund as 68.90 was);
    -- fixture re-recorded; 100 on-GCD, 99 timed, 10 real (all late, cost class), median 0.760
    -- { 0.76, 10 } -> { 0.71, 5 } re-pin a4bb3482df -> 2ba0dc8425 (rogue-repin@e0694fb14, R6: re-set to the reading;
    -- integ/rogue stage 2, Fable ruling): 91 on-GCD, 87 timed, 5 real (all late), median 0.710
    -- { 0.71, 5 } -> { 0.71, 6 } (aura-walk-gainfade@dfdd9e3f6, L2202; 1.0.3 stage 1 ruling): the 14.30 Mutilate "never"
    -- row becomes a real "late 0.93" row (the plain in-combat aura walk now sees the gain and fade between two drains, so
    -- the icon shows, late); a count raised by a better row, not a regression: 91 on-GCD, 88 timed, 6 real, median 0.710
    rogue_assassination = { 0.71, 6 }, -- 0.33, 13 -> 0.44, 13 lane cp-fact-2 (L1832): Relentless Strikes counted only at 100% (owner L1397; the log's rolls below it are unseen energy, energy secret: 55.20 Mutilate 0.56 -> 0.83, 59.90 1.20 -> 1.35, 108.34 1.75 -> 2.00) and the point fact's 0.3 s hold (68.90 Mutilate in:cost -> 0.52 late: the dodged 67.70 Mutilate's refund decided 0.5 s on, lo floored at the post-spend pool + the share, no regen); 155.94 / 161.94 / 165.44 / 170.94 late -> in:cost (no expected Relentless over the truth); fixture re-recorded; 99 on-GCD, 98 timed, 10 real (all late), median 0.440; 0.20, 13 -> 0.33, 13 re-pin e4ef929e54 -> ab0f00e4fc: the new gear sets' random energy procs (Darkmantle 4-piece 27788 +20, Stormshroud 3-piece 23863 +30; unmodelled, owner L1396/L1397) are unseen energy gains, energy being secret; fixture re-recorded; 99 on-GCD, 98 timed, 13 real (all late, cost class), median 0.330; 0.28, 36 -> 0.20, 14 re-pin e5a9cd2a2d -> e4ef929e54: the gear change (four slots, Darkmantle out) re-times the log, the pack is logically unchanged; 78 timed, 14 real (all late; cost class)
    -- { 0.20, 18 } -> { 0.24, 20 } re-pin e2842f0a78: cost class; 6 of the 7 large rows follow a 27788 energize (6 in
    -- the new log, 2 in the old: 21.18, 56.26, 64.69, 65.49, 69.00, 83.96), the rest the floor's lag (gap BQ/CE)
    -- { 0.24, 20 } -> { 0.24, 21 } R42 (the replay answers fight_remains from the log): only rows that were
    -- "never" moved, now timed (176.62 eviscerate late 0.19 s)
    -- { 0.11, 6 } -> { 0.28, 1 } re-pin ab0f00e4fc -> a4bb3482df (RP-ROG): the a4bb Slow Main Hand gear drops the
    -- Stormshroud set (23863: 12 -> 0 gains) and its gcd-class rows; one real row left, sinister_strike 159.20 cost late
    -- 0.28 s after a Darkmantle 4-piece 27788 (+20, 157.85; unseen, energy secret, owner L1397); 107 on-GCD, 105 timed
    -- { 0.28, 1 } -> { 0.24, 2 } re-pin a4bb3482df -> 2ba0dc8425 (rogue-repin@e0694fb14; integ/rogue stage 2, Fable
    -- ruling): 48.60 Eviscerate 0.03 s after Darkmantle 27788 at 48.57; 54.80 Sinister Strike, an exact-cost press (40 ->
    -- 0) after Darkmantle 27788 at 50.49 (unseen random gains, energy secret, L1397); 105 on-GCD, 101 timed, 2 real
    -- (late), median 0.240
    rogue_combat = { 0.24, 2 }, -- 0, 0 -> 0.11, 6 re-pin e4ef929e54 -> ab0f00e4fc: the new gear sets' random energy procs (Darkmantle 4-piece 27788 +20, Stormshroud 3-piece 23863 +30; unmodelled, owner L1396/L1397) are unseen energy gains, energy being secret; fixture re-recorded; 108 timed, 6 real late, median 0.110: sinister_strike 159.43 cost class 1.68 s (lo-truth -51.5 after the 27788 at 159.39), sinister_strike 86.53 / 128.03 gcd class 0.92 / 0.63 s after a 23863 gain (85.83, 127.04); 0.24, 21 -> 0, 0 re-pin e5a9cd2a2d -> e4ef929e54: the gear change (four slots, Darkmantle out) and the dropped 4-point Eviscerate branch re-time the log; 104 timed, no real row
    -- 0.9 batch, floor unchanged: the 0.8.6 hotfix e405c8ae5 (bisected: the Rogue tip merged on 0ca856b0b green, on
    -- cb3214b4a red, on e405c8ae5 itself red; not split by the hotfix's parts, stealth state or avoid undo) moves the
    -- 136.25 vanish (off-GCD) never -> late 0.50; its garrote stays in:grain (b -0.05 -> 0.00, predicted a 0 -> 0.50);
    -- real 5 (late 5), median 0.070
    -- { 0.11, 5 } -> { 0.07, 9 } re-pin ab0f00e4fc -> a4bb3482df (RP-ROG): the re-timed log has 6 gcd-class 0.07 s rows
    -- like ab0f's (43.10 / 120.10; 39.00, 74.00, 84.00, 106.50, 125.00, 151.00) and one slack 0.059 (104.50); cost rows
    -- slice_and_dice 36.40 (0.66 s: wowsims casts 0.03 s after a Darkmantle 27788, unseen) and death_mark 57.97 (lo 2.1
    -- under, est exact: the band); fixture re-recorded; 99 on-GCD, 98 timed, 9 real (all late), median 0.070
    -- { 0.07, 9 } -> { 0.07, 5 } re-pin a4bb3482df -> 2ba0dc8425 (rogue-repin@e0694fb14, R6: re-set to the reading;
    -- integ/rogue stage 2, Fable ruling): 112 on-GCD, 110 timed, 5 real (early 1, late 4), median 0.070
    rogue_subtlety = { 0.24, 4 }, -- 0.07, 5 -> 0.24, 4 re-pin 09ff1b358c -> 90ac634298 (ROGUE-112, rogue-112b@a58781db1; Fable for the owner 2026-12-17, L1397: the proc named): the re-export and its new APL re-time the log; fixture re-recorded; 104 timed, real on-GCD rows base (5) 27.00 shank late 0.50, 35.00 slice_and_dice 0.07, 39.00 hemorrhage 0.07, 61.10 hemorrhage 0.07, 150.00 hemorrhage early 0.40 -> tip (4) 27.00 shank 0.50, 31.80 hemorrhage 0.24 (lo 20.3 under the truth, 0.02 s after Darkmantle 4-piece 27788 +20 at 31.78), 116.10 hemorrhage 0.07, 124.20 rupture 0.46 (lo 20.6 under, after 27788 at 124.11); 61.10 -> 116.10 is one row out and one in (the new log has no cast at 61.10, its hemorrhage is a cost row at 61.60; the old had none at 116.10), the same gcd 0.07 shape; median 0.240; 0.07, 5 -> 0.11, 5 re-pin e4ef929e54 -> ab0f00e4fc: the new gear sets' random energy procs (Darkmantle 4-piece 27788 +20, Stormshroud 3-piece 23863 +30; unmodelled, owner L1396/L1397) are unseen energy gains, energy being secret; fixture re-recorded; 106 timed, 5 real late (hemorrhage 2, ghostly_strike 1, rupture 1, +1), median 0.110; 0.17, 40 -> 0.07, 5 re-pin e5a9cd2a2d -> e4ef929e54: the gear change (four slots, Darkmantle out) and the Hemorrhage energy term re-time the log (Death Mark shuts Eviscerate); 98 timed, 5 real late (hemorrhage 3, death_mark 2); 0.20, 45 -> 0.15, 32 -> 0.17, 40 (gap CE): as rogue_assassination, a mark inside the ready wait
    -- { 0.21, 7 } -> { 0.71, 16 } re-pin e2842f0a78 (lane 15, R6): the build's own list (Magma and Windfury Totems,
    -- Fire Nova the filler at 375, Skyborne); 85 decisions, 16 real (10 early, 6 late); by class cooldown 15, cost 9, gcd 43
    -- { 0.71, 16 } -> { 0.38, 34 } 0.7 re-pin (e5a9cd2a2dfc, lane shaman, R6, owner ruling option b, reversible): 92
    -- decisions, early 26 / late 8, by class cooldown 23 / cost 10 / gcd 46 (earth_shock 11, stormstrike 6, fire_nova 6,
    -- shown 0.2-0.8 s before wowsims's cast). Cause as the Enhancement loop bar then (a react p90 bar of 8, since
    -- reverted to 3): the conservative mana lower bound loses cost ties at the oracle's exact edge, re-timed by CN8's queue window; no cast
    -- lost. Not traced row by row (deferral)
    -- { 0.38, 34 } -> { 0.40, 34 } (regen phase lane, R6, cause harness: the indexed poll clock (ledger L606/L667;
    -- the replay world ticks no regen): the decision window moved, timing fixture re-recorded; median 0.400, 34 real)
    -- { 0.40, 34 } -> { 1.05, 7 } re-pin e5a9cd2a2d -> e4ef929e54 (lane repin-shaman-09, R6): Stormstrike 8 s (hotfix push
    -- 113722), Maelstrom Weapon 10 a minute at 5/5 (was 20) and the Five Thunders gear (6250 mana) re-time the list: 75
    -- decisions, 7 real (5 early: earth_shock, fire_nova x2, stormstrike x2 shown 0.37-1.23 s before wowsims's cast at
    -- its GCD's end, the gcd/slack class above; 2 late: flame_shock at 114.54 / 136.81, cost class, lo 3.9 / 5.5 under
    -- the truth at the crossing, gap BT), median 1.050: fewer, larger rows. With lane
    -- mana-09 merged (Stormstrike 122) 14 cost-class rows move by <= 0.07 s (late flame_shock 114.54 0.94 -> 0.90, 136.81
    -- 1.28 -> 1.30).
    -- { 1.05, 7 } -> { 1.23, 3 } (cause: replay GCD-edge artifact removed, harness-gcd-edge-09): 75 decisions, 3 real (1 early:
    -- fire_nova at 32.63, a slack-class row shown 1.23 s before wowsims's cast; 2 late: the flame_shock cost rows), median
    -- 1.230: the four other early rows (earth_shock, fire_nova, stormstrike x2) were replay GCD ends a log step off the next
    -- cast's rise
    -- 0.9 batch, floor unchanged: gap-as-09 4a24d1895 (the swing-avoid give-back, L1304; bisected: green at 55d027f98,
    -- red at its merge 8160d3d28) moves flame_shock at 28.31 never -> in:grain; real 3, median 1.230
    -- { 1.23, 3 } -> { 1.23, 4 } (CORE-REGEN-120, L2349 whole-step mana floor): stormstrike 93.70 and 149.00 in:cost ->
    -- late 0.14 -> 0.24 (cost class, lo-truth -7.03 -> -11.10 / -8.16 -> -12.20: one 0.1 s step at the 41/s Improved
    -- Stormstrike rate); real 4 (all late), median 0.240
    -- On SHA-120's 4348258107 log (CORE-REGEN x integ merge) the floor moves no verdict: real 3 (early 1, late 2), median
    -- 0.950 (nine cost rows one 0.1 s step later); the 4 stays as slack until FLOORS
    -- { 1.23, 4 } -> { 0.13, 2 } re-pin f93a490633 (REPIN-135-SHAMAN, the new log and its ranks): flame_shock 97.26 late 0.16 and
    -- stormstrike 177.78 late 0.13 (cost class, lo one or two 0.1 s steps under the truth)
    shaman_enhancement = { 0.13, 2 },
    -- { 0.48, 54 } -> { 2.20, 3 } re-pin 0.7 (lane shaman, R6): 91 decisions, 3 real (all late, cost class: the Major
    -- Mana Potion / Demonic Rune refills the belief cannot see leave lo ~2630 under the truth, gaps.md "Potion mana
    -- refill"; Lightning Bolt at its top rank's 198 where wowsims down-ranks, gap BL), median 2.20; the count falls from
    -- 54 with the new build's list (Lava Burst gone)
    -- { 2.20, 3 } -> { 1.22, 2 } re-pin e5a9cd2a2d -> e4ef929e54 (lane repin-shaman-09, R6): the request is unchanged; the log moves
    -- with Searing Totem's 2.425 s cadence, the resist constant 8L + 19 and the Weakness Analyzer's 6 min cooldown (one
    -- use): 90 decisions, 2 real, both late lightning_bolt (104.93 cost class, lo 2.3 under the truth; 176.89 the
    -- fight's end), median 1.220
    -- { 1.22, 2 } -> { 1.49, 3 } re-pin e4ef929e54 -> ab0f00e4fc (lane repin-ab0f-shaman, R6): the new build (gear, imbue
    -- 20750, distance 20, 180 s / 1 target) and its list (Fire Nova above Elemental Mastery, Chain Lightning `mana.pct_lo>40`
    -- only): 98 decisions, 3 real, all late lightning_bolt: 115.94 and 120.40 the cost class (lo 1.9 and 2.0 under the
    -- truth, as 104.93 at the old pin), 176.89 the fight's end as before; median 1.490
    -- { 1.49, 3 } -> { 1.61, 3 } (RES-1, L1828 jump rule; NOJUMP scratch = base): after Lightning Bolt spends (144 in the
    -- log) the belief's top sits under the truth (108.11: hi 181.2 after the spend, truth 211.1; 119.0: hi 49.5, truth
    -- 103.8; that spend's booking not traced), so yeses there are jumps (seven from 108.11): rungs not pins, their windows
    -- learn no regen; 115.94 / 120.40 late 1.39 / 1.49 -> 1.60 / 1.61 with est-truth +7.0 / +6.7 -> +0.7 / +2.0
    -- { 1.61, 3 } -> { 0.20, 1 } re-pin f93a490633 (REPIN-135-SHAMAN, the new log): lightning_bolt 120.00 early 0.20: at
    -- the last Bolt's end (119.78) wowsims queues its Major Mana Potion, ready at 120.00, and holds the Bolt for it; ours does not
    shaman_elemental = { 0.20, 1 },
    -- 1.000, 18 (Warlock lane, Task 13; first clean run on 5d62f44c+): Shadow Bolt's 2.5 s cast, the next icon ready
    -- at the GCD's end inside it (Shadow's Mind Flay likewise). Count 18 -> 21 on fix 31 (06eec227): G4 keeps
    -- Corruption believed, so 12 more decisions are shown (never 22 -> 10), 3 of them a Shadow Bolt's early 1.0 s.
    -- Count 21 -> 23 on Task 16 (pack expects): decisions 12 and 15 (Shadow Bolt) moved from never to early (~1.0 s);
    -- never 10 -> 8; median 1.00 unchanged
    -- { 1.00, 23 } -> { 0.00, 0 } (Task 16, R6 and L82 M5: the floor follows the measurement; the fixture's 83 timed
    -- decisions all in grain since 5049ede22 and R42; the kit's fsr seed moves 142.50 wrack never -> in grain)
    -- Re-pin e4ef929e54 (60 decisions, 56 timed, real 0): the 127.13 Wrack row read 1.13 s early before
    -- harness-gcd-edge-09 5654d9dad (a replay GCD end 1 ms past the next rise cleared the client's GCD flag); in grain
    -- since, fixture re-recorded
    -- { 0.00, 0 } -> { 0.43, 1 } re-pin a4bb3482df (rp-wlk, R6): 66 decisions, 59 timed, real 1: 155.43 corruption shown 0.43 s
    -- early (the GCD end + 0.1 s after the 153.43 Wrack, whose interrupt_if opens at 155.43, two ticks in; Corruption
    -- faded at 154.54): ours shows Corruption at the GCD's end, wowsims casts it when the Wrack channel's interrupt_if
    -- lets it go. Untraced; not "a DoT fell before the Wrack's GCD end", since Bane at 53.18 and Corruption at 118.13
    -- fell early in their Wracks and are in grain (a ledger row proposed with the DoT near-expiry rows, rp-wlk r2)
    -- { 0.43, 1 } -> { 0.00, 0 } L2142 (HAR-1b; FLOOR-1b): the replay client's Wrack channel ended at wowsims's
    -- 2nd-tick clip (155.43), so channel_remains read 0.43 at the GCD end and the interrupt_if opened early; with the
    -- full 6 s channel 155.43 is in grain (-0.03); 66 decisions, 59 timed, real 0; fixture re-recorded
    -- fixture re-recorded re-pin a4bb3482df -> 09ff1b358c (1.1.0 WLK, L2234): upstream's Affliction rewrite (the Cooldowns (Aff)
    -- group, Life Tap under 6% mana); 76 -> 72 on-GCD decisions, real 0 as before; floor unchanged
    -- the four builds' fixtures re-recorded at f93a490633 (1.3.5, Phase 1 gear); the replay's character has the gear's haste
    warlock_affliction = { 0.00, 0 },
    -- Searing Pain's 1.5 s cast equals the GCD, so nearly every decision is absorbed at the grain. 0.10, 3 -> 0.20, 1,
    -- owner ruling 2026-10-26: gap BD's cast-bar fix removed the small misses; decision by decision none worse and
    -- none new; the median of the rest rose (the one left: life_tap 0.2 s early)
    -- { 0.30, 1 } -> { 0.30, 10 } R42 (the replay answers fight_remains from the log): only rows that were
    -- "never" moved, now timed
    -- (never 25 -> 2; 9 of them 0.2-0.3 s early, the Searing Pain grain as above); median 0.20
    -- { 0.30, 10 } -> { 0.00, 0 } re-pin e2842f0a78 (Task 16, R6, L82 M5): 114 decisions, 103 timed all in grain,
    -- never 11 (A: the refill-blind Life Tap, R50)
    -- fixture re-recorded (hotfix 0.8.6, the core's missable rule keeps a running brand through a missed Searing
    -- Pain, as wowsims's OutcomeLanded-only Demonic Brand): 27.00 corruption and 33.10 immolate never -> in grain;
    -- 103.90 life_tap and 122.00 soul_fire tie -> in grain, their tie partners 102.40 / 120.50 searing_pain tie ->
    -- never; floor unchanged
    warlock_demonology = { 0.00, 0 },
    -- 0.500, 5: Incinerate's 2.0 s cast, likewise. { 0.50, 5 } -> { 0.50, 16 } R42 (the replay answers
    -- fight_remains from the log): only rows that were "never" moved, now timed
    -- (never 28 -> 0; 12 of them early at the cast's grain); median 0.40
    -- { 0.50, 16 } -> { 0.00, 0 } re-pin e2842f0a78 (Task 16, R6, L82 M5): 107 decisions, 97 timed all in grain
    warlock_destruction = { 0.00, 0 },
    -- 0.900, 16: Shadow Bolt's, likewise. -> { 0.20, 1 } re-pin e2842f0a78 (Task 16, R6, L82 M5): 100 decisions, 1
    -- real (shadow_bolt late 0.20 s), the rest in grain or tie, never 24
    -- fixture re-recorded (hotfix 0.8.6, the same brand hold through the Searing Pain misses at 19.71, 30.00 and
    -- 156.59): the 11 rows after them never or tie -> in grain, the tie partners 18.24 / 28.53 searing_pain tie ->
    -- never, 162.57 life_tap stays never (predicted 1.531 -> 1.561); floor unchanged
    -- { 0.20, 1 } -> { 0.23, 1 } re-pin a4bb3482df (rp-wlk, R6): the one real row is now 143.63 shadow_bolt early 0.23
    -- (was late 0.20): the log queues item 250937, the Major Spellblasting Potion the pack omits (L2120), at 143.26 for
    -- 143.63, so wowsims's Shadow Bolt waits for it and ours does not
    -- fixture re-recorded re-pin a4bb3482df -> 09ff1b358c (1.1.0 WLK, L2234): the Immolate line is hidden upstream, the
    -- trinket 272438 now rides in the cooldowns group; 103 -> 98 on-GCD decisions; floor unchanged (it holds)
    -- { 0.23, 1 } -> { 0.12, 1 } re-pin f93a490633 (1.3.5): the row is 47.77 shadow_bolt late 0.12: the cooldowns lines wait
    -- for Bane of Doom's last 15 s, which start 0.12 s after the GCD, and the walk stops there (EARLY_EXIT)
    warlock_shadow_brand = { 0.12, 1 },
    -- 0.900, 18: Shadow Bolt's, likewise; 14 -> 18 on fix 31 (never 37 -> 28). -> { 0.20, 8 } re-pin e2842f0a78 (Task
    -- 16, R6, L82 M5; R49's stand-in DoT lines): 93 decisions, 8 real all early (shadow_bolt 4 max 0.30, life_tap 2,
    -- immolate 1), never 20
    -- { 0.20, 8 } -> { 0.00, 0 } (re-pin e4ef929e54, R6): 93 decisions, real 0; the 8 early rows were the replay GCD
    -- edge (a GCD end a log step past the next rise), fixed by harness-gcd-edge-09 5654d9dad; fixture re-recorded
    -- fixture re-recorded re-pin a4bb3482df -> 09ff1b358c (1.1.0 WLK, L2234): the potion line's text only (the offensive
    -- potion is a shared action now, omitted as before); 103 -> 102 on-GCD decisions; floor unchanged
    warlock_sm_ruin = { 0.00, 0 },
    -- 0.880, 5 (was 0.80, 6): the world's parry haste (decision 63); the tie hand-back moves 177.88 sunder late -> never
    -- 0.680, 6 (fix 40): a short answer read before our own gain shows is no rung, so 177.88 sunder never -> early 0.68
    -- { 0.68, 6 } -> { 1.21, 4 } (re-pin e2842f0a78, lane 14, R6): after the replay's GCD fix every early row is in
    -- grain; the four left are late, each a cost wait on a same-instant gain wowsims casts on: 102.65 Mortal Strike
    -- (3.80: a white crit's 34.2 rage logged at the cast, heard one landing lag later, so the queue waits a swing),
    -- 40.05 / 90.05 Sunder and 110.05 Mortal Strike (1.81 / 1.21 / 0.21: an Anger Management tick crosses the cost
    -- 0.05 s before the cast; the belief's lo sits 1.5-6.9 under the truth)
    -- -> { 1.81, 2 } (0.7 warrior lane, R6; re-pin 4b0030a44b/e5a9cd2a2d, fixtures re-recorded): 67 decisions, 2 real, both late
    -- cost waits (Execute 2.01, Sunder Armor 1.81 on a same-instant gain wowsims casts on)
    -- -> { 0.90, 2 } (re-pin e5a9cd2a2d -> e4ef929e54, 0.9 warrior lane, R6; harness-gcd-edge merged): 67 decisions, 2
    -- real, both late cost waits (Mortal Strike 3.80, Spearing Strike 0.90)
    -- -> { 0.20, 4 } (re-pin ab0f00e4fc -> a4bb3482df, RP-WAR, R6): 92 decisions, 4 real (3 late, 1 early): the new
    -- log's (Pre-BiS Arms gear: Destiny's 3.53 s swings and Weaponmaster's extra swings): Mortal Strike 63.68 late 1.31
    -- (cost: a swing and a Weaponmaster crit, 48.6 rage, at 63.58, heard a landing lag later), Sunder Armor 126.07 late
    -- 1.04 (cost, lo 2.9 under), Slam 176.58 late 0.14 (GCD edge), Sunder Armor 77.60 early 0.20 (slack)
    -- -> { 1.65, 1 } (re-pin d4c2819d1c -> f93a490633, REPIN-135-WARRIOR, R6): one real row of the four allowed is left, so the
    -- median is that row's: Reckless Swings 23.85 early 1.65, the same as at d4c2819d1c. After a queued Heroic Strike takes the
    -- swing (21.23) swings.mh_actual stays at the swing before it, so mainhand_remains reads 0 and `mainhand_remains<=1`
    -- opens at the GCD's end (core, L2512 (1)). Execute 162.45 (late 0.15) went with the re-timed fight
    -- -> { 0, 0 } (SWING-CLOCK-135, L2512 (1)): the core's clock moves at a queued strike's swing too: 23.85 is in grain
    warrior_arms = { 0, 0 },
    -- 0.51, 35 (was 0.48, 32): harness corrected to the measured swing timing (2026-10-22); 0.44 (fix 40): Whirlwind at
    -- 57.09 and 117.06 late -> early 0.09 and 0.06
    -- { 0.52, 26 } -> { 0.90, 19 } (lane 14, replay world fix, as druid_guardian's): 6 early GCD-chain rows in grain,
    -- the 19 left all late; -> { 0.42, 13 } re-pin e2842f0a78 (R6: the new log's 87 decisions, 13 real, all late)
    -- -> { 0.42, 14 } (0.7 warrior lane, R6): 95 decisions, 14 real, all late (Bloodthirst x7, Whirlwind x3, Sunder x3), median 0.40
    -- -> { 1.12, 5 } (re-pin e5a9cd2a2d -> e4ef929e54, 0.9 warrior lane, R6; harness-gcd-edge merged): 100 decisions, 5
    -- real, all late cost waits on a gain wowsims casts on inside one poll: Bloodthirst 24.66 (0.21) and Whirlwind 50.51
    -- (1.69), the old fixture's rows; Bloodthirst 70.00 (1.12, an Anger Management tick crosses 30 at the cast's
    -- instant; the belief read 25-30 against 29.7), 99.90 (1.32, a swing's rage between two polls) and 142.09 (0.20).
    -- The old log's 57.00-104.50 rows left with the new log's re-timing and the GCD-edge fix (not split per row); the
    -- median rises because the small rows left, no row grew
    -- -> { 0.17, 9 } (re-pin e4ef929e54 -> ab0f00e4fc, R6): 101 decisions, 9 real, all late; the new log's (wowsims's
    -- rage rules #1069/#1099 re-time the fight): the old kit reads the same 9 at median 0.17 on it. Cost waits with the
    -- belief 4.7-17.2 under the log's rage at wowsims's cast (the old rows' class): Bloodthirst 26.40 (1.45), 98.30
    -- (0.13), 105.10 (0.64), Sunder Armor 44.00 (0.99), 46.40 (0.17), Execute 168.82 (1.70); GCD edges 0.07-0.17:
    -- Reckless Swings 112.30, Sunder Armor 129.80, Death Wish 151.27
    -- -> { 0.64, 9 } (warrior-swing-width, L1456 i, 81a216585: the sim's forecast swing floor steps value - width, no
    -- Unbridled Wrath proc): the same 9 rows; Sunder Armor 44.00 (0.99 -> 1.22) and 46.40 (0.17 -> 0.92) now wait for
    -- the next main-hand swing (45.21 / 47.31) instead of a proc the floor cannot promise; A/B with only that floor
    -- line reverted reproduces the old fixture
    -- -> { 0.64, 10 } (lo-truth-gate fix (a), L1504/L1538/L1560, ruling L1568): the re-recorded timing fixture moves the
    -- belief lower in all 7 changed rows (Whirlwind 53.15, Bloodthirst 98.30, Sunder Armor 124.96, Rend 136.96,
    -- Overpower 139.36, Execute 161.30, and the Whirlwind 101.30 gcd row); the one new late row, Whirlwind 101.30 (0.68 s
    -- late), is an honest floor on the tip (rung lo = est = 25.000 vs truth 29.898 after the 100.334 main-hand credit is
    -- fully netted against the 100.00 rung); the base side was not traced (base tree removed after the bite test)
    -- floor unchanged under L1793 (arms-trace-2 item 6): the 84.98 heroic_strike queue row in:grain -> late 0.49; swing
    -- scale: base calibrated 1.30 on a window holding proc rage; hf stays 1.00
    -- -> { 0.68, 11 } (form-reread, L2037): the same-frame form rule keeps the stance across the replay's one-poll form-0
    -- answer at 1093.12 / 1152.23; the one moved row, Whirlwind 53.15 (cost on), never -> late 1.89 s; real 10 -> 11, median 0.68
    -- -> { 0.19, 8 } (re-pin ab0f00e4fc -> a4bb3482df, RP-WAR, R6): 165 decisions, 8 real, all late (Bloodthirst 4,
    -- Whirlwind 2, Rend 1, Execute 1; cost waits on a gain wowsims casts on, and two GCD edges 0.10 / 0.16)
    -- -> { 0.20, 8 } (fury-weapons@2e7a56e8e, L2131): the a4bb log's off hand in the Fury world; 8 real still, median 0.19 -> 0.20;
    -- 14 fixture rows moved (Heroic Strike queue/landing, cost waits), fixture re-recorded
    -- -> { 0.43, 12 } (re-pin 09ff1b358c -> 4348258107, WAR 1.2.0, L2339, R6): the new log (upstream's preset talents
    -- with Spearing Strike, Execute under Whirlwind: casts 486 -> 529) is another fight; 103 decisions, 12 real, all
    -- late, each a white swing's rage that lands 0.00-0.11 s before wowsims's cast (0.70 s for the Overpower swap, inside
    -- the off hand's ticket) and is not yet in the belief's floor (lo 6.7-24.5 under the log): Bloodthirst 24.75 (0.24),
    -- 89.74 (2.11), 105.56 (1.07), 137.13 (0.76), Whirlwind 30.75 (0.34), 127.32 (0.89), Sunder Armor 81.16 (0.12),
    -- Death Wish 150.42 (0.44), Execute 179.23 (0.67); GCD ends on the same class: Overpower 77.88 (0.43), Execute
    -- 148.82 (0.13), 157.92 (0.20). None is a Spearing Strike or Battle Stance row (the old class only; old median 0.19)
    -- -> { 0.18, 2 } (re-pin 4348258107 -> f93a490633, REPIN-135-WARRIOR, R6): another fight from Reckless Swings' 1.5 s global
    -- cooldown on; 114 decisions, 2 real, both late Bloodthirsts: 36.00 (0.18, a GCD end), 98.00 (0.69, cost, lo 8.8 under)
    -- -> { 0.18, 3 } (SWING-CLOCK-135): the core's clock is the belief's now (0.16 s off before); Bloodrage's line opens 0.26 s
    -- before wowsims's at the GCD end of 147.66 and the Execute it pays 0.06 s before (grain is 0.05): the third row
    warrior_fury = { 0.18, 3 },
    -- new pack (RP-WAR, re-pin a4bb3482df, R6 first measurement): 2 real, both late: Overpower 10.00 (0.71, cost: lo 2.9
    -- under) and Execute 149.06 (0.12, GCD edge)
    -- -> { 0.71, 1 } (re-pin a4bb3482df -> 09ff1b358c, WAR 1.1.0, L2234): 90 decisions, 1 real: the same Overpower 10.00
    -- (0.71, cost: lo 2.9 under); the Execute 149.06 row is gone with the re-timed execute phase (upstream's Execute
    -- rework, EV-0272), so the median is that one row's. Fixture re-recorded
    -- -> { 0.71, 2 } (re-pin 09ff1b358c -> 4348258107, WAR 1.2.0, L2339, R6): 92 decisions, 2 real: the same Overpower
    -- 10.00 (0.71) and Sunder Armor 164.86 (0.14, at a GCD end): the main hand's swing (+16.2, Unbridled Wrath +1, Reckless
    -- Swings +5) lands 0.07 s before wowsims's cast, the old cost class; median 0.14, the floor keeps 0.71
    -- -> { 0.17, 4 } (re-pin 4348258107 -> f93a490633, REPIN-135-WARRIOR, R6): the re-timed fight's 94 decisions, 4 real, median
    -- 0.17: Overpower 10.00 (late 0.71, as before); Execute 154.77 and 165.91 (late 0.17 / 0.16, a white
    -- swing's rage 0.57 / 0.04 s before the cast, inside the GCD); Overpower 91.41 (early 1.81): the Whirlwind that opened its
    -- window (87.98) was dodged 0.1 s after a white swing, and from then for 3.4 s the belief's rage floor read 9.99 over
    -- the log's 2.7 (L2072): a replay artifact, the client still showed the pool before the spend when the press was heard
    -- -> { 0.17, 2 } (SWING-CLOCK-135 C): mended, a cast first shows the rage gains before it; the early Overpower and one
    -- Execute row are gone
    warrior_fury_2h = { 0.17, 2 },
    -- { 0.38, 11 } -> { 0.37, 3 } re-pin e2842f0a78 (lane 14, R6; after 5049ede22's GCD fix): 98 decisions, 3 real, all
    -- early, class aura: Shield Slam 49.84 (0.24), Sunder Armor 71.77 / 143.44 (0.37 / 0.44): wowsims queues Shield Block
    -- (`Queueing up 2565 to cast at`) and casts the on-GCD ability at that instant, after ours shows it ready
    -- -> { 0.37, 4 } (0.7 warrior lane, R6): 97 decisions, 4 real, all late, median 0.18 (Thunder Clap x2 0.32, Demoralizing
    -- Shout 0.31, Revenge 0.18: cost and cooldown edges at the cast's instant)
    -- -> { 0.41, 6 } (re-pin e5a9cd2a2d -> e4ef929e54, 0.9 warrior lane, R6; harness-gcd-edge merged): 99 decisions, 6
    -- real, all late, each a gain from a hit taken (or its block's +5) inside the poll before wowsims's cast: Rend 11.23
    -- (0.81; 6.6 < 7 until the 11.14 partial block), Shield Slam 30.43 (0.81), 49.62 and 61.62 (0.41), Sunder Armor
    -- 71.22 and Revenge 171.19 (0.41); the new log's Pre-BiS gear and 770 healing re-time the hits (the old log had 4)
    -- -> { 0.48, 12 } (re-pin e4ef929e54 -> ab0f00e4fc, R6): 98 decisions, 12 real (11 late, 1 early); the new log's
    -- (wowsims's rage rules #1069/#1099 re-time the hits): the old kit reads the same 12 at median 0.48 on it. Cost waits
    -- with the belief 0.7-19.7 under the log's rage at wowsims's cast: Revenge 18.44 and 68.74, Sunder Armor 23.23,
    -- 88.42 and 153.22 (1.00), Shield Slam 49.54, 71.14 and 92.74 (0.48), Rend 143.22 (0.41), Sunder Armor 116.24 early
    -- (0.34); GCD edges: Shield Slam 64.44 (0.19), Sunder Armor 158.12 (1.00)
    -- -> { 0.48, 7 } (re-pin ab0f00e4fc -> a4bb3482df, RP-WAR, R6): 266 decisions, 7 real, all late cost waits on a
    -- hit taken's rage inside the poll before wowsims's cast (Shield Slam 77.37 0.91, 91.74 / 103.74 0.48, 161.42 0.41;
    -- Sunder Armor 72.54 0.94; Revenge 89.34 0.48; Demoralizing Shout 166.22 0.41)
    -- -> { 0.48, 6 } (hs-forecast@9e7f86749, L2199; Fable 1.0.2 review ruling B5): NOT a gain. The Shield Slam 103.74 row
    -- went late 0.48 -> never (the queued Heroic Strike is now paid at its swing; the same row as the replay floor's
    -- 0.97 -> 0.96), and a never row is not counted as real, so real 7 -> 6 and never 3 -> 4 by one missing icon
    -- kept at the re-pin 09ff1b358c -> 4348258107 (WAR 1.2.0, L2339): 100 decisions, 6 real, median 0.40, all late cost
    -- waits on a hit taken's rage (its block's, with the +5 of 1310318; one parry's +5) 0.06-0.09 s before
    -- wowsims's cast: Demoralizing Shout 42.43, Sunder Armor 49.62 and 102.42 (0.40), Shield Slam 128.80, 140.80 and
    -- 155.20 (0.43)
    -- -> { 0.48, 7 } (re-pin 4348258107 -> d4c2819d1c, PROT-REPIN-121, R6; upstream's new Balanced talents re-time the
    -- fight, pack and engine unchanged): 97 decisions, 7 real, median 0.41. 6 late cost waits on a boss swing's
    -- damage-taken rage (with its block's +5 of 1310318 but at 73.82) 0.08 s before wowsims's cast: Revenge 42.70,
    -- Shield Slam 45.10, 66.70, 73.90 (1.00 then; never since L2397, below) and 153.10, Sunder Armor 148.30 (0.41); 1 early (the e2842f0a78 class):
    -- Shield Slam 170.30 (0.20), wowsims queues Shield Block to its cooldown's end (170.296) and casts Shield Slam then
    -- -> { 0.41, 6 } (FLOORS-W2C, eng-l2397@3810aef80): NOT a gain (L2199's precedent): Shield Slam 73.90 goes from late
    -- 1.00 to never as first icon (third at 3.20 behind Revenge 1.70 and Heroic Strike 2.80; wowsims casts it then); never
    -- 5 to 6; median .410
    warrior_protection = { 0.41, 6 },
}

--- The ready-time check of replay `R` (timing.lua) on spec `spec` after its run: prints "<label> wowsims timing:
--- <line>", diffs the decisions against tests/Forever/fixtures/timing_<spec>.lua (TIMING=record rewrites it) and
--- asserts the spec's M.READY floor. The fixture is the default arm's: every other arm, a gated one too, records its
--- distance from it (L2499). Returns the summary and the line.
function M.ready(label, spec, R)
    local P = setmetatable({ reaction = knob(spec, "reactionTimeMs"), queue = knob(spec, "queueDelay") }, {
        __index = timing.P,
    })
    local rows = timing.rows(R.timing, P)
    local s = timing.summary(rows, R.timing.flips, P)
    local line = timing.line(s)
    print(label .. " wowsims timing: " .. line)
    local path = M.FIXTURES .. "timing_" .. spec .. ".lua"
    if os.getenv("TIMING") == "record" then
        local git = assert(io.popen("git rev-parse --short HEAD"))
        local head = git:read("*l")
        git:close()
        local knobs = {}
        for _, k in ipairs({ "REACT", "G7", "HOLD", "TICK", "reaction", "queue" }) do
            knobs[#knobs + 1] = k .. " " .. P[k]
        end
        timing.write(
            path,
            rows,
            ("Generated by tests/Forever/helpers/wowsims.lua (TIMING=record) on %s: do not edit. %s"):format(
                head,
                table.concat(knobs, ", ")
            )
        )
    end
    local want = dofile(path)
    local floor = assert(M.READY[spec], "no ready-time floor for " .. spec)
    if ab.arm() ~= "default" then -- a provider arm records how many decisions moved off the fixture (providers §4.1)
        local moved = math.abs(#want - #rows)
        for i = 1, math.min(#want, #rows) do
            local r = rows[i]
            moved = moved
                + (util.deepcompare(want[i], { r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] }) and 0 or 1)
        end
        ab.record(label .. " timing", ("%d of %d decisions off the fixture; %s"):format(moved, #want, line), moved == 0)
        ab.check(s.realMedian <= floor[1] + 1e-9 and s.real <= floor[2], label .. " timing floor", line)
        return s, line
    end
    assert.are.equal(#want, #rows, "decisions in " .. path)
    for i, r in ipairs(rows) do
        assert.are.same(want[i], { r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9] }, path .. " decision " .. i)
    end
    -- the fixture comparison is the gate (any decision's change fails it); the count floor documents the real set
    assert.is_true(s.realMedian <= floor[1] + 1e-9 and s.real <= floor[2], line)
    return s, line
end

--- The replay gate of content `C` on spec `spec`'s log: prints "<label> wowsims: <line>", asserts the engine's health
--- (pack_gate.health) and decisions on-GCD >= `floor`. `o`: replay.new's knobs over the character's forms, the
--- request's target creature type, its distance (M.distance), the content's shared category cooldowns (C.SHARED) and
--- the content WORLD's regen and fsr; the character's pool the log's (M.logged); then the ready-time check (M.ready).
--- Returns the summary and the line.
--- (re-pin design §3a, decision 11) The windows' drift guard on headless instance `H`, polled every `poll` seconds
--- [0.2: the loop's 5 Hz]: every open the forecast predicts (an `open_window` line's or a handler's, through
--- state.openWindow, at the open's query_time) from an update a poll or less before it (plus the recheck's 0.01 pad)
--- is matched by the belief's
--- open of that window (Facade.Window's openedAt, read at each `tick`) within one poll; drift is flicker. A prediction
--- made further ahead is made again by the updates after it, so only the freshest counts. The forecast clears an
--- open_window line's last result at every reset (State.lua CopyWindows), so a line held true opens again at each
--- update while the window is down: an up window ignores it (no refresh: no new open, nothing recorded), and a down
--- one (closed by a cast the belief also saw) is a fresh open, held to the belief like any, so a held line is never a
--- false miss while the belief's window is up. `tick(base)` reads the belief (`base`: the run clock's zero, for the
--- times listed); `misses()` lists each unmatched predicted open as "<window> at <time> s", in time order; also
--- returned: the predicted and believed opens ({ name, time }). Lua windows only (design §12): an APL window's slot 2+
--- forecast opens are never sent by design (rule 8); M.windowOps checks those keys. The wrapper hands back
--- openWindow's result: the core acts on it (an open_window line, a sequence's OPEN, a strict start).
function M.windowGuard(H, poll)
    poll = poll or 0.2
    local S, F = H.Hekili.State, H.ns.Facade
    local predicted, believed, lastAt, zero = {}, {}, {}, 0
    local open = S.openWindow
    S.openWindow = function(name, ...)
        local w = S.window[name]
        local was = w and w.up and w.elapsed == 0
        local r = open(name, ...)
        -- one poll ahead at most, plus the recheck's pad past a clock's crossing (Scripts.lua: 0.01)
        if
            H.Hekili.Class.windows[name]
            and w
            and w.up
            and w.elapsed == 0
            and not was
            and S.query_time - S.now <= poll + 0.02
        then
            predicted[#predicted + 1] = { name, S.query_time }
        end
        return r
    end
    local function tick(base)
        zero = base or 0
        for name in pairs(H.Hekili.Class.windows) do
            local up, at = F.Window(name)
            if up and at ~= lastAt[name] then
                lastAt[name] = at
                believed[#believed + 1] = { name, at }
            end
        end
    end
    local function misses()
        local out, seen = {}, {}
        for _, p in ipairs(predicted) do
            local key = p[1] .. ("%.3f"):format(p[2])
            local hit = false
            for _, b in ipairs(seen[key] and {} or believed) do
                hit = hit or (b[1] == p[1] and math.abs(b[2] - p[2]) <= poll + 1e-6)
            end
            if not seen[key] and not hit then
                out[#out + 1] = ("%s at %.2f s"):format(p[1], p[2] - zero)
            end
            seen[key] = true
        end
        return out
    end
    return tick, misses, predicted, believed
end

--- (fable-eng3-decision.md Q3, fable-eng3b-decision.md Q2; design §12) The APL windows' checks on headless instance
--- `H`, through transparent wrappers on the belief's VS.WindowOp (the sends) and on I.WindowOps (the Drain's replay, its
--- first windows step; the Drain calls it through `I`). Judged when the replay returns, before the Drain folds anything
--- newer (member casts, combat end, a target swap, an expiry: the windows matrix's rules, not the replay's), one rule
--- for every key, strict or plain: (1) up or closed: each key with an OPEN or CLOSE in the batch is up if its last one
--- was an OPEN, down if a CLOSE; skipped and counted (`rebuilt`) for a replay in which the belief rebuilt its APL rows
--- (W.gen changed). (2) The harness's own accounting across the call (the belief's counters restart at combat start,
--- inside the same Drain's fold): the buffer's length at entry is the operations sent since the last replay (else
--- lost at send: over the bound, or discarded by a Build), and applied + refused + dropped rise by that length; refused
--- and dropped are summed over the run. Call `tick(now)` after each poll's passes (a Drain, then the passes:
--- headless.cycle): no operation waits past a Drain, and no key goes up in the belief more often than OPENs were sent
--- for it. `done()` adds the run's refused and dropped and returns the failures (text, the up-or-closed ones first in
--- each replay), the counts per key { OPEN, CLOSE, STEP, step1 (STEPs to step 1), up (ticks seen up), step (the last
--- seen up), parks (edges onto the park step past the last member) } and the run's { sent, applied, refused, dropped,
--- rebuilt } (replays).
function M.windowOps(H)
    local VS, VSI = H.ns.VirtualState, H.ns.VirtualStateInternal
    local Q, W = VSI.winOps, VSI.win
    local keys, fails, batch, upWas, stepWas, edges = {}, {}, {}, {}, {}, {}
    local acct = { sent = 0, applied = 0, refused = 0, dropped = 0, rebuilt = 0 }
    local sinceTick, sinceReplay = Q.n, Q.n -- anything already buffered is replayed and counted as sent
    local function count(key)
        keys[key] = keys[key] or { OPEN = 0, CLOSE = 0, STEP = 0, step1 = 0, up = 0, parks = 0, step = 0 }
        return keys[key]
    end
    local op = VS.WindowOp
    VS.WindowOp = function(key, code, arg)
        local k = count(key)
        sinceTick, sinceReplay, acct.sent = sinceTick + 1, sinceReplay + 1, acct.sent + 1
        if code == 1 then
            k.OPEN, batch[key] = k.OPEN + 1, 1
        elseif code == 2 then
            k.CLOSE, batch[key] = k.CLOSE + 1, 2
        elseif code == 3 then
            k.STEP, k.step1 = k.STEP + 1, k.step1 + (arg == 1 and 1 or 0)
        end
        return op(key, code, arg)
    end
    local replay = VSI.WindowOps
    VSI.WindowOps = function(...)
        local n, a0, r0, d0, gen = Q.n, Q.applied, Q.refused, Q.dropped, W.gen
        local r = replay(...)
        local t = VSI.clock or 0
        local da, dr, dd = Q.applied - a0, Q.refused - r0, Q.dropped - d0
        if W.gen ~= gen then
            acct.rebuilt = acct.rebuilt + 1
        else
            for key, code in pairs(batch) do
                local up = VS.Window(key)
                if code == 1 and not up then
                    fails[#fails + 1] = ("%s: OPEN sent, not up at %.2f s"):format(key, t)
                elseif code == 2 and up then
                    fails[#fails + 1] = ("%s: CLOSE sent, still up at %.2f s"):format(key, t)
                end
            end
        end
        if n ~= sinceReplay then
            fails[#fails + 1] = ("%d sent, %d buffered at the replay at %.2f s (lost at send)"):format(
                sinceReplay,
                n,
                t
            )
        end
        if da + dr + dd ~= n then
            fails[#fails + 1] = ("%d replayed, applied %d refused %d dropped %d at %.2f s"):format(n, da, dr, dd, t)
        end
        acct.applied, acct.refused, acct.dropped = acct.applied + da, acct.refused + dr, acct.dropped + dd
        for key in pairs(batch) do
            batch[key] = nil
        end
        sinceReplay = 0
        return r
    end
    local function tick(now)
        local defs = VSI.def and VSI.def.aplWindows or {}
        if Q.n > sinceTick then
            fails[#fails + 1] = ("%d operations waiting past a Drain at %.2f s"):format(Q.n - sinceTick, now)
        end
        sinceTick = 0
        for _, d in ipairs(defs) do
            local key = d.key
            local up, _, _, _, step = VS.Window(key)
            local k = count(key)
            if up then
                k.up, k.step = k.up + 1, step
                if not upWas[key] then
                    edges[key] = (edges[key] or 0) + 1
                    if edges[key] > k.OPEN then
                        fails[#fails + 1] = ("%s: up at %.2f s without an OPEN sent"):format(key, now)
                    end
                end
                local n = type(d.steps) == "table" and #d.steps or 0
                if n > 0 and step > n and not (stepWas[key] and stepWas[key] > n) then
                    k.parks = k.parks + 1
                end
            end
            upWas[key], stepWas[key] = up, up and step or nil
        end
    end
    local function done()
        if acct.refused > 0 or acct.dropped > 0 then
            fails[#fails + 1] = ("refused %d, dropped %d (last %s)"):format(
                acct.refused,
                acct.dropped,
                tostring(Q.lastDrop)
            )
        end
        return fails, keys, acct
    end
    return tick, done
end

--- `o.stubWindowOp` (the gate's self-test only): the belief's VS.WindowOp does nothing, beneath the checks' wrapper.
--- Returns the summary, the line and M.windowOps's counts per key.
function M.gate(label, C, spec, floor, o)
    C = M.logged(C, spec)
    local L = loop.new(C)
    local R = replay.new(M.log(spec), L.oracle, M.replayOptions(C, spec, o))
    local tick, misses, predicted, believed = M.windowGuard(L.us)
    if o and o.stubWindowOp then
        L.us.ns.VirtualState.WindowOp = function() end
    end
    local opsTick, opsDone = M.windowOps(L.us)
    local m = loop.replay(L, R, {
        on = function(_, steps, t)
            tick(steps[1].base)
            opsTick(steps[1].base + t)
        end,
    })
    local r, line = loop.summary(m), loop.line(m)
    print("\n" .. label .. " wowsims: " .. line)
    local missed = misses()
    local failed, keys = opsDone()
    local sent = {}
    for key, k in pairs(keys) do
        sent[#sent + 1] = ("%s %d/%d/%d up %d step %d"):format(
            key:match("[^:]*$"),
            k.OPEN,
            k.STEP,
            k.CLOSE,
            k.up,
            k.step
        )
    end
    table.sort(sent)
    print(
        ("%s windows: %d forecast opens, %d belief opens, drift %d [%s]; APL OPEN/STEP/CLOSE [%s], failed %d [%s]"):format(
            label,
            #predicted,
            #believed,
            #missed,
            table.concat(missed, "; "),
            table.concat(sent, "; "),
            #failed,
            table.concat(failed, "; ", 1, math.min(#failed, 5))
        )
    )
    assert.are.same({}, failed, label .. ": an APL window operation the belief did not follow")
    pack_gate.health(m, r, line)
    assert.are.same({}, missed, label .. ": a forecast window open the belief did not make within one poll")
    ab.check(r.decisions >= floor, label, line) -- a bar: recorded in a provider arm (providers spec §4.1)
    M.ready(label, spec, R)
    return r, line, keys
end

--- The leveling gate of content `C` (its pack drives the loop's own world at C's level, `fights` [1] fights of 120 s,
--- one instance): prints "<label> live L<level>: ..." and asserts no error, raise or unlisted read, at least one press,
--- and never idle longer than `limit` seconds [6: four GCDs] in a row with a known on-GCD ability the world would
--- accept. Idle: in combat, our GCD free, no cast in progress, no on-GCD press this tick (an off-GCD press is idle). Returns the worst idle and the line.
--- `stat` "median": each fight a fresh boot (its own first fight), and the bar is the median of the per-fight worsts.
function M.live(label, C, limit, fights, stat)
    limit = limit or 6
    local median = stat == "median"
    local L = loop.new(C)
    local c = C.character()
    local known = {}
    for _, id in ipairs(c.known) do
        known[id] = true
    end
    local abilities = L.oracle.Hekili.Class.abilities
    local worst, presses, errors = 0, 0, 0
    local worsts = {} -- per fight (median)
    for seed = 1, fights or 1 do
        if median and seed > 1 then
            L = loop.new(C)
            abilities = L.oracle.Hekili.Class.abilities
        end
        local streak, last, fightWorst = 0, 0, 0
        local run = loop.run(L, seed, {
            duration = 120,
            on = function(run, _, t)
                local us = run.us
                -- the run's own GCD-idle tick (in combat, GCD free, no on-GCD press): an off-GCD press is still idle
                local gcdIdle = run.idle > last
                last = run.idle
                local idle = t >= loop.PULL and gcdIdle and t >= (us.castUntil or 0)
                local usable = false
                if idle then
                    for _, row in ipairs(L.answers) do
                        local a = known[row[1]] and abilities[row[1]]
                        if a and a.gcd ~= "off" and row[2](run.W, us, us.power) then
                            usable = true
                            break
                        end
                    end
                end
                streak = (idle and usable) and streak + 1 or 0
                fightWorst = math.max(fightWorst, streak)
            end,
        }, { { H = L.us } })
        worst = math.max(worst, fightWorst)
        worsts[seed] = fightWorst
        presses = presses + run.presses
        errors = errors + run.errors + run.raises + #run.misses
    end
    local seconds = worst * loop.TICK
    local line = ("worst idle %.1f s with a usable on-GCD ability (limit %.1f), presses %d, errors %d"):format(
        seconds,
        limit,
        presses,
        errors
    )
    if median then
        table.sort(worsts)
        local n = #worsts
        seconds = (worsts[math.floor((n + 1) / 2)] + worsts[math.floor(n / 2) + 1]) / 2 * loop.TICK
        local fmt = "median worst idle %.1f s over %d fresh fights (limit %.1f), worst %.1f s, presses %d, errors %d"
        line = fmt:format(seconds, n, limit, worst * loop.TICK, presses, errors)
    end
    print("\n" .. label .. " live L" .. c.level .. ": " .. line)
    assert.are.equal(0, errors, line)
    assert.is_true(presses > 0, line)
    ab.check(seconds <= limit + 1e-9, label .. " live", line) -- a bar: recorded in a provider arm (providers §4.1)
    return seconds, line
end

return M
