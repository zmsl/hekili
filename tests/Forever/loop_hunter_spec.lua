-- tests/Forever/loop_hunter_spec.lua (class-completion plan, "The per-pack gate"): stock Hekili headless as a level 60
-- Hunter in each pack (tests/Forever/helpers/hunter_world.lua) against the harness's world; the turret worlds shoot
-- Auto Shots on the ranged hand (W.startRanged), the mob swings at us (our dodges open Mongoose Bite). `make check`
-- runs 3 fights a pack (#slow); `make test-hunter` the 20 (#hunter). Each gate also asserts its flagged lines ran
-- (review focus 5).
-- The 20-fight gates live one pack a file (loop_hunter_<pack>_spec.lua), so `make test-hunter` runs them in parallel.
local headless = require("Game.harness.headless")
local loop = require("Game.harness.loop")
local pack_gate = require("Forever.helpers.pack_gate")
local hw = require("Forever.helpers.hunter_world")

-- pack, the label its line prints
local PACKS = { { "Survival", "Survival" } }
-- every pack: the weave pack, then wowsims's non-weave builds (owner 2026-11-12, ledger L661); the Beast Mastery and
-- Marksmanship weave packs are retired (L1154)
local ALL = {
    PACKS[1],
    { "BeastMasteryTurret", "Beast Mastery Turret" },
    { "MarksmanshipTurret", "Marksmanship Turret" },
    { "SurvivalTurret", "Survival Turret" },
    { "SurvivalMelee", "Survival Melee" },
}

describe("the Hunter loop worlds", function()
    for _, pk in ipairs(ALL) do
        local name = pk[1]
        it(name .. ": boots, and maps every ability the pack can recommend that the character knows", function()
            local C = hw[name]
            local H = headless.new({ character = C.character(), pack = C.PACK })
            assert.are.same({}, H.loadErrors)
            local unmapped = {}
            for _, list in pairs(H.Hekili.DB.profile.packs[C.PACK].lists) do
                for _, entry in ipairs(list) do
                    local a = entry.action and H.Hekili.Class.abilities[entry.action]
                    if a and a.id and H.ctl.known[a.id] and not hw.MAP[entry.action] then
                        unmapped[#unmapped + 1] = entry.action
                    end
                end
            end
            assert.are.same({}, unmapped)
            assert.is_false(pcall(C.resolve, "not_an_ability", H))
        end)
    end

    -- Each melee world's build is its log's, as the turret worlds' (F1 HUN H1): the header's talents, and Strider Kick
    -- known only with its talent (1317257: the 09ff1b358c weave build dropped it, Survival Melee keeps it)
    it("Survival and Survival Melee: the log header's talents, Strider Kick only with its talent", function()
        local ws = require("Forever.helpers.wowsims")
        local out = {}
        for _, pk in ipairs({ { "Survival", "hunter_survival" }, { "SurvivalMelee", "hunter_survival_melee" } }) do
            local want = {}
            for _, t in ipairs(ws.header(pk[2]).talents) do
                want[t[1]] = t[2]
            end
            local c = hw[pk[1]].character()
            assert.are.same(want, c.talents, pk[1])
            out[pk[1]] = hw[pk[1]].IDS.strider_kick ~= nil
        end
        assert.are.same({ Survival = false, SurvivalMelee = true }, out)
    end)

    -- HUN H2: the 09ff1b358c weave turns Aimed Shot on (`$use_aimed_shot = true`) and its log casts rank 6 (20904); the
    -- Survival character knows it (it was unknown to the replay's engine, so wowsims's Aimed Shot read as our Multi-Shot)
    it("Survival: knows Aimed Shot, which its log casts", function()
        local C = hw.Survival
        local H = headless.new({ character = C.character(), pack = C.PACK })
        local log = require("Forever.helpers.wowsims").log("hunter_survival")
        assert.is_truthy(log:find("Casting {SpellID: 20904}", 1, true), "the log casts Aimed Shot rank 6")
        assert.is_truthy(H.ctl.known[20904], "Aimed Shot rank 6 unknown")
    end)

    -- Gap BV: the Survival weave export carries Resourcefulness (440529) 2/2; wowsims cuts the strikes' cost 60% under
    -- it (its log's 40-mana Raptor Strike). World and belief agree.
    it("price Raptor Strike under the builds' Resourcefulness and Efficiency, the world and the pack alike", function()
        local out = {}
        for _, pk in ipairs(PACKS) do
            local C = hw[pk[1]]
            local H = headless.new({ character = C.character(), pack = C.PACK })
            out[pk[1]] = { C.resolve("raptor_strike", H).cost, H.Hekili.State.action.raptor_strike.cost }
        end
        assert.are.same({ Survival = { 40, 40 } }, out)
        -- every Resourcefulness-cut ability of the Survival kit: the world's price is the pack's (the client pays whole
        -- mana, so the world's is floored)
        local C = hw.Survival
        local H = headless.new({ character = C.character(), pack = C.PACK })
        for _, k in ipairs({ "mongoose_bite", "wing_clip", "strider_kick" }) do
            assert.are.equal(H.Hekili.State.action[k].cost, math.floor(C.resolve(k, H).cost), k)
        end
    end)

    -- Trainer-taught, as wowsims's character (its APL names resolve to the trainer rank, book_ranks.go): every Hunter
    -- log casts Serpent Sting rank 8 (13555) for 230 (Marksmanship's Efficiency 5/5 since 09ff1b358c: 195.5) and Aspect of the Hawk
    -- rank 6 (14322), never the Guide books' 25295 / 25296
    it("know no book rank: Serpent Sting is rank 8's price, the world and the pack alike", function()
        local out = {}
        for _, pk in ipairs(ALL) do
            local C = hw[pk[1]]
            local H = headless.new({ character = C.character(), pack = C.PACK })
            out[pk[1]] = {
                ("%.2f"):format(C.resolve("serpent_sting", H).cost),
                ("%.2f"):format(H.Hekili.State.action.serpent_sting.cost),
                H.ctl.known[25295] or false,
                H.ctl.known[25296] or false,
            }
        end
        local rank8, mm = { "230.00", "230.00", false, false }, { "195.50", "195.50", false, false }
        assert.are.same({
            Survival = rank8,
            BeastMasteryTurret = rank8,
            MarksmanshipTurret = mm,
            SurvivalTurret = rank8,
            SurvivalMelee = rank8,
        }, out)
    end)

    -- Each world's pool and regen are its wowsims log's (OtherID 2 regen ticks, 0.1 s apart): the max mana, the casting
    -- tick (Tag 1; with each casting-share aura's boost) and the tick outside the five-second rule (Tag 2)
    for _, pk in ipairs(ALL) do
        it(pk[1] .. ": the pool and the five-second rule's rates are its wowsims log's", function()
            local Wd = hw[pk[1]].WORLD
            local f = Wd.fsr[0]
            local spec = "hunter_" .. pk[2]:lower():gsub(" ", "_")
            local log = assert(io.open("tests/Forever/wowsims/" .. spec .. ".log")):read("*a")
            assert.are.equal(
                tonumber(log:match("Spent [%d.]+ mana from {SpellID: %d+} %([%d.]+ %-%-> [%d.]+%) of (%d+) total")),
                Wd.max
            )
            local rows = { { 1, f[2] }, { 2, f[1] + f[2] } }
            for _, a in pairs(f.auras or {}) do -- S = f[1] / (1 - c) with no static share c here
                rows[#rows + 1] = { 1, f[2] + a.share * f[1] }
            end
            for _, t in ipairs(rows) do
                local tick = t[2] / 10
                local row = ("Gained %.3f mana from {OtherID: 2, Tag: %d}"):format(tick, t[1])
                local hit = log:find(row, 1, true)
                -- 4348258107's lazy regen credit may log a run of ticks as one line: its amount is N ticks, N as it prints
                local lump = ("Gained ([%%d.]+) mana from {OtherID: 2, Tag: %d}[^\n]- in (%%d+) ticks"):format(t[1])
                for g, n in log:gmatch(lump) do
                    hit = hit or math.abs(tonumber(g) - tonumber(n) * tick) < 1e-3 * tonumber(n)
                end
                assert.is_truthy(hit, row)
            end
        end)
    end

    -- No cost cut under Bestial Wrath (L2234: The Beast Within, DB2 -50%, is not modelled; wowsims omits it, wowsims
    -- over DB2 on conflicting costs). The world's truth: the charge (the press's whole cost: no `price`) and the
    -- client's answer; the BM Turret build has no Efficiency (189 whole).
    it("keeps every cost whole under Bestial Wrath: the world's charge and the client's answer", function()
        local C = hw.BeastMasteryTurret
        local H = headless.new({ character = C.character(), pack = C.PACK })
        local by = {}
        for _, u in ipairs(C.usable(H)) do
            by[u[1]] = u[2]
        end
        local id = H.Hekili.Class.abilities.arcane_shot.id
        local W, e = { t = 10, truth = {} }, { guid = "Player-1", auras = {} }
        local shot, bw = C.resolve("arcane_shot", H), C.resolve("bestial_wrath", H)
        bw.effect(W, e)
        local after = C.resolve("arcane_shot", H)
        assert.are.same({ 189, 206, 189 }, { shot.cost, bw.cost, after.cost })
        assert.are.same({ false, false, false }, { shot.price ~= nil, bw.price ~= nil, after.price ~= nil })
        assert.are.same({ false, true }, { (by[id](W, e, 188)), (by[id](W, e, 189)) })
    end)

    -- The client answers IsSpellUsable by spell ID, each rank at its own cost (owner L2234: a lower rank is cast on
    -- purpose, cheaper): Aimed Shot rank 1 is usable on 75 mana while rank 6 (310) is short; Serpent Sting rank 4 on 80.
    it("answers each rank's usability at that rank's own cost", function()
        local C = hw.BeastMasteryTurret -- no Efficiency in its build: whole prices
        local H = headless.new({ character = C.character(), pack = C.PACK })
        local by = {}
        for _, u in ipairs(C.usable(H)) do
            by[u[1]] = u[2]
        end
        local W, e = { t = 10, truth = {} }, { guid = "Player-1", auras = {} }
        local function ok(id, power)
            return (by[id](W, e, power))
        end
        assert.are.same({ true, false, true, false }, { ok(19434, 80), ok(20904, 80), ok(13551, 80), ok(13555, 80) })
        assert.are.same({ false, true }, { ok(19434, 74), ok(20904, 310) })
    end)

    -- A rank key (HUN-C step 4: the turret packs cast Aimed Shot rank 1 and Serpent Sting rank 4) presses its own rank's
    -- ID at that rank's price (the world and the pack alike), answered by the client on its original's ranks; its
    -- cooldown is its original's category (a rank 1 Aimed Shot holds rank 6 and Multi-Shot, and back).
    it("presses a rank key's own ID at its rank's price, on its original's cooldown", function()
        local C = hw.BeastMasteryTurret -- no Efficiency in its build: whole prices
        local H = headless.new({ character = C.character(), pack = C.PACK })
        local S = H.Hekili.State.action
        local out = {}
        for _, k in ipairs({ "aimed_shot_rank1", "serpent_sting_rank4" }) do
            local p = C.resolve(k, H)
            out[k] = { p.spell, ("%.2f"):format(p.cost), ("%.2f"):format(S[k].cost), p.ids[1] }
        end
        assert.are.same({
            aimed_shot_rank1 = { 19434, "75.00", "75.00", 19434 },
            serpent_sting_rank4 = { 13551, "80.00", "80.00", 1978 },
        }, out)
        -- the rest is its original's: the cast time, the range bracket and the avoid table (a ranged sting is missed
        -- only, never dodged)
        local same = {}
        for k, o in pairs({ aimed_shot_rank1 = "aimed_shot", serpent_sting_rank4 = "serpent_sting" }) do
            local p, q = C.resolve(k, H), C.resolve(o, H)
            same[k] = { p.cast, p.range, p.outcomes }
            assert.are.same({ q.cast, q.range, q.outcomes }, same[k], k)
        end
        assert.are.same({ 2, { 8, 35 }, "miss" }, same.aimed_shot_rank1)
        local cd = {}
        local function hit()
            return {}
        end
        -- Strider Kick in the category too (DB2 and wowsims: Category 2, its 8 s; L2357), each at the pressed one's length
        for _, k in ipairs({ "aimed_shot_rank1", "aimed_shot", "multi_shot", "strider_kick" }) do
            local e, W = { cdUntil = {}, auras = {} }, { t = 10, hit = hit }
            local p = C.resolve(k, H)
            hw.MAP[k].effect(W, e, p, { aura = {} })
            local keys = {}
            for key, at in pairs(e.cdUntil) do
                keys[#keys + 1] = key .. "=" .. (at - 10)
            end
            table.sort(keys)
            cd[k] = keys
        end
        assert.are.same({
            aimed_shot_rank1 = { "aimed_shot=6", "multi_shot=6", "strider_kick=6" },
            aimed_shot = { "aimed_shot_rank1=6", "multi_shot=6", "strider_kick=6" },
            multi_shot = { "aimed_shot=6", "aimed_shot_rank1=6", "strider_kick=6" },
            strider_kick = { "aimed_shot=8", "aimed_shot_rank1=8", "multi_shot=8" },
        }, cd)
    end)

    -- Improved Arcane Shot shortens Arcane Shot's own cooldown only (live tooltip, ForeverProbe talent export 19454:
    -- "Does not affect the cooldown of abilities which share a cooldown with Arcane Shot"; L2357): the world puts the
    -- full 6 s on Summon Hawk, in the truth and in the client's read of Summon Hawk's ranks.
    it(
        "puts the full 6 s on Summon Hawk after an Arcane Shot, Improved Arcane Shot shortening Arcane Shot's own",
        function()
            local C = hw.BeastMasteryTurret -- Improved Arcane Shot 2/5 (its log's talents)
            local H = headless.new({ character = C.character(), pack = C.PACK })
            local p = C.resolve("arcane_shot", H)
            local emitted = {}
            local W = {
                t = 10,
                hit = function()
                    return {}
                end,
                emit = function(ev)
                    emitted[#emitted + 1] = ev
                end,
            }
            local e = { cdUntil = {}, auras = {}, target = {} }
            hw.MAP.arcane_shot.effect(W, e, p, { aura = {} })
            local hawk = {}
            for _, id in ipairs(H.Hekili.Class.abilities.summon_hawk.copy) do
                hawk[id] = true
            end
            hawk[H.Hekili.Class.abilities.summon_hawk.id] = true
            local own = true
            for _, id in ipairs(p.ids) do
                own = own and not hawk[id]
            end
            assert.are.same(
                { 5.4, 16, true },
                { math.floor(p.cooldown * 1000 + 0.5) / 1000, e.cdUntil.summon_hawk, own }
            )
            assert.are.equal(1, #emitted)
            assert.are.same({ "cooldown", e, 6 }, { emitted[1].kind, emitted[1].src, emitted[1].cd })
            local ids = {}
            for _, id in ipairs(emitted[1].ids) do
                ids[#ids + 1] = hawk[id] or id
            end
            assert.are.same({ true, true, true, true }, ids) -- every Summon Hawk rank
        end
    )

    -- The observer hands the usability answers a proxy of us (its own view of our form), never the entity itself, so
    -- a window that tests the swing's target by identity never opens for the client.
    it("answers Mongoose Bite's window through the observer's proxy of us: our dodge within 5 s", function()
        local C = hw.Survival
        local H = headless.new({ character = C.character(), pack = C.PACK })
        local by = {}
        for _, u in ipairs(C.usable(H)) do
            by[u[1]] = u[2]
        end
        local id = H.Hekili.Class.abilities.mongoose_bite.id
        local e = { guid = "Player-1" }
        local W = { t = 10, truth = {} }
        assert.is_false((by[id](W, e, 100)))
        W.truth[1] = { t = 8, kind = "swing", dst = e, act = "DODGE" }
        assert.is_true((by[id](W, e, 100)))
        assert.is_true((by[id](W, setmetatable({}, { __index = e }), 100)))
    end)

    -- 120 -> 180 s (HUN H1, the 09ff1b358c build: no Strider Kick, so Wing Clip takes those GCDs and the rolls move):
    -- seed 1's first 120 s hold no dodge of the mob's swing (0 of 61); its 180 s fight has one, and its bite
    it("presses Mongoose Bite through the client: the dodge reaches IsSpellUsable, the APL's line fires", function()
        local L = loop.new(hw.Survival)
        local presses = 0
        local run = loop.run(L, 1, { duration = 180 }, { { H = L.us } })
        for _, k in pairs(run.pressed) do
            if k == "mongoose_bite" then
                presses = presses + 1
            end
        end
        assert.is_true(presses > 0, "Mongoose Bite presses in 180 s at seed 1: " .. presses)
    end)
end)

describe("the headless Hunter gates, 3 fights a pack #slow", function()
    for _, pk in ipairs(ALL) do
        it(
            pk[2] .. " solo, level 60, one mob, 3 fights of up to 3 minutes: the first icon against the oracle's",
            function()
                local r, line = pack_gate.solo(pk[2], hw[pk[1]], 3, nil, "seeds 1-3")
                print(pk[2] .. " focus ticks: " .. r.focus)
                assert.is_true(r.focus > 0, "no flagged line ran: " .. line)
            end
        )
    end
end)

-- Gap 13 (wowsims unitDistance): the world at 25 yd, then in melee. Survival (wowsims.com)'s melee lines are the
-- translator's `target.within5` (the weave's move variant's in-melee arm; the loops run Movement OFF), read against the
-- engine's range bracket. Twice: on the DB2's ranges (Combat Range 0-5), and live-shaped: the live client reads
-- maxRange 0 for a melee strike and answers its range check against 5 yd (ForeverProbe dump 2026-11-07, Warrior).
describe("the Hunter at range, then in melee", function()
    for _, live in ipairs({ false, true }) do
        it(
            "brackets the distance from the kit's ranges and opens the melee list only in reach"
                .. (live and ", live-shaped" or ""),
            function()
                local loop = require("Game.harness.loop")
                local fake = require("Game.State.helpers.fake_api")
                local base = hw.Survival
                local MOVE, SECRET = loop.PULL + 12, loop.PULL + 20
                local C = setmetatable({}, { __index = base })
                function C.character()
                    local c = base.character()
                    for _, key in
                        ipairs(live and { "raptor_strike", "mongoose_bite", "strider_kick", "wing_clip" } or {})
                    do
                        for _, id in ipairs(hw.Survival.IDS[key] or {}) do
                            c.ranges[id] = { 0, 0, 5 }
                        end
                    end
                    return c
                end
                C.WORLD = setmetatable({
                    distance = 25,
                    script = function(W, us)
                        base.WORLD.script(W, us)
                        W.at(MOVE, function()
                            W.moveTo(us, 5)
                        end)
                    end,
                }, { __index = base.WORLD })
                local L = loop.new(C)
                local H = L.us
                local pack = H.Hekili.Engine.settings.packs[C.PACK]
                local gated = 0
                for _, e in ipairs(pack.lists.default) do
                    -- the bracket is the variant's in-melee arm, its own line ending in the term (R51: the move arm,
                    -- `toggle.movement&(<the weave's move>)`, is a copy where the weave group is called; Wing Clip keeps its
                    -- Strider Kick condition before the term)
                    gated = gated + (("&" .. e.criteria):match("&target%.within5$") and 1 or 0)
                end
                -- Explosive Trap, Raptor Strike, Strider Kick, Mongoose Bite, Immolation Trap, Wing Clip (09ff1b358c's weave
                -- gained Explosive Trap; the pack keeps the Strider Kick line though this build lacks the talent)
                assert.are.equal(6, gated)
                local MELEE = { mongoose_bite = true, strider_kick = true, immolation_trap = true, wing_clip = true }
                local seen = { far = {}, near = {}, secret = {}, aged = {} }
                local run = loop.run(L, 1, {
                    duration = 30,
                    on = function(r, steps, t)
                        if t >= SECRET then
                            H.ctl.distance.target = fake.SECRET -- every range read secret from here
                        end
                        -- the pull's and the move's first second, and the second around the 1.5 s age-out (review I1)
                        if
                            t < loop.PULL + 1
                            or (t >= MOVE and t < MOVE + 1)
                            or (t >= SECRET + 1 and t < SECRET + 2)
                        then
                            return
                        end
                        local phase = t < MOVE and "far"
                            or (t < SECRET and "near" or (t < SECRET + 1 and "secret" or "aged"))
                        local tg = H.Hekili.State.target
                        local s = seen[phase]
                        -- each read's one value over the phase ("mixed" when it changed)
                        local S = H.Hekili.State
                        local ok, why = S:IsUsable("raptor_strike") -- on the next swing: the bracket's reach
                        local reads = {
                            within = tg.within5,
                            outside = tg.outside5,
                            usable = ok or why ~= "target beyond melee range", -- (a queued strike refuses too)
                            inRange = S.action.raptor_strike.in_range,
                        }
                        for key, v in pairs(reads) do
                            if s[key] == nil then
                                s[key] = v
                            elseif s[key] ~= v then
                                s[key] = "mixed"
                            end
                        end
                        s.distance = tg.distance
                        local first = steps[1].q.name[1]
                        s.melee = (s.melee or 0) + (MELEE[first] and 1 or 0)
                    end,
                }, { { H = H } })
                local function view(x)
                    return { x.within, x.outside, x.usable, x.inRange, x.distance }
                end
                -- [20, 25]: LibRangeCheck's bracket (the harness double; range plan R2); Raptor Strike out of reach
                assert.are.same({ false, true, false, false, 22.5 }, view(seen.far))
                assert.are.same({ true, false, true, true, 2.5 }, view(seen.near)) -- [0, 5]
                assert.are.same({ true, false, true, true, 2.5 }, view(seen.secret)) -- the last plain bracket stays
                -- 1.5 s with no plain answer: unknown (review I1), which never blocks
                local aged = view(seen.aged)
                assert.are.same({ true, true, true, true }, { aged[1], aged[2], aged[3], aged[4] }, aged[5])
                assert.is_true(seen.aged.melee > 0)
                assert.are.equal(0, seen.far.melee)
                assert.is_true(seen.near.melee > 0)
                assert.is_nil(run.refused.range) -- nothing recommended out of its range, Raptor Strike included
                assert.are.same({}, H.errors)
                -- a new target with every range read secret: unknown, and unknown never blocks
                H.Fire("PLAYER_TARGET_CHANGED")
                assert(headless.cycle(H, H.ctl.now + 0.2))
                assert.are.equal("unknown", H.ns.VirtualState.TargetRange().basis)
                local S = H.Hekili.State
                local _, why = S:IsUsable("raptor_strike")
                assert.are.same(
                    { true, true, true },
                    { why ~= "target beyond melee range", S.target.within5, S.target.outside5 }
                )
            end
        )
    end
end)

-- L1374 (windows design v6 10.2): hha is the Beast Mastery Turret pack's own APL sequence, keyed per display; the class
-- registers no hha window. User report (v0.7.3, L1060): after the first fight the hawk sequence never came back until a
-- reload. The sequence opens when its line is reached in each fight (Hunter's Mark and Serpent Sting up), steps on the
-- casts, parks and restarts (restart_sequence), and combat end closes it. Its line is bound to the fight (`time>0`,
-- fable-eng3b-decision.md Q1, L1919): walked out of combat it would reopen at combat end's own poll and count the
-- driver's last press of the fight into the next pull (seed 8 is the first fight after such a press).
describe("Beast Mastery Turret's hha sequence", function()
    -- fable-eng3-decision.md Q1 test 5: never parked more than one poll per loop (a restart the offset rule held back
    -- would show as a longer park)
    it(
        "opens in every fight at its first member after the pull, and loops; parked one poll per loop at most",
        function()
            local loop = require("Game.harness.loop")
            local L = loop.new(require("Forever.helpers.hunter_world").BeastMasteryTurret)
            assert.is_nil(L.us.Hekili.Class.windows.hha)
            local W = L.us.ns.VirtualStateInternal.win
            local KEY = "Beast Mastery Turret (wowsims.com):hha#Primary"
            local FIGHTS = 8
            local first, up, loops, prev, parked, longest = {}, {}, 0, 0, 0, 0
            local fight, lastRun, early = 0, nil, {}
            loop.tally(L, FIGHTS, {
                on = function(run, steps, t)
                    if steps[1].H ~= L.us then
                        return
                    end
                    if run ~= lastRun then
                        fight, lastRun = fight + 1, run
                    end
                    local w = W.byKey[KEY]
                    local isUp, step = w and W.up[w], w and W.step[w] or 0
                    if isUp and t < loop.PULL then
                        early[#early + 1] = ("fight %d up at %.1f s (step %d)"):format(fight, t, step)
                    end
                    if isUp and first[fight] == nil then
                        first[fight] = step
                    end
                    up[run] = up[run] or isUp
                    if isUp and step == 1 and prev == 4 then
                        loops = loops + 1 -- parked past the third member, then restarted
                    end
                    prev = isUp and step or 0
                    parked = prev == 4 and parked + 1 or 0
                    longest = math.max(longest, parked)
                end,
            })
            local n = 0
            for _, was in pairs(up) do
                n = n + 1
                assert.is_true(was)
            end
            assert.are.equal(FIGHTS, n)
            -- closed before every pull, and the first tick it is up reads the first member (never a step carried in)
            assert.are.same({}, early)
            local notFirst = {}
            for f = 1, FIGHTS do
                if first[f] ~= 1 then
                    notFirst[#notFirst + 1] = ("fight %d first up at step %s"):format(f, tostring(first[f]))
                end
            end
            assert.are.same({}, notFirst)
            assert.is_true(loops > 0, "hha never restarted")
            assert.is_true(longest <= 1, "parked " .. longest .. " polls in a row")
        end
    )
end)

-- SET-D (r2): the Use Summon Hawk / Use Arcane Shot settings. Off by default on Marksmanship Turret (rows unchanged);
-- on, its priority runs the same hha APL sequence as Beast Mastery Turret's (rule 14b, the recipe's `sequences`);
-- with Use Arcane Shot off the lone Summon Hawk line takes over; Beast Mastery with the hawk off never recommends it.
describe("the Use Summon Hawk and Use Arcane Shot settings", function()
    -- one 40 s fight of `content` with `values` set on its priority, as a player sets them: presses by key, and the
    -- in-combat order of the hawk and Arcane Shot presses
    local function fight(content, values)
        local L = loop.new(content)
        local hk = L.us.Hekili
        local pack = hk.DB.profile.packs[content.PACK]
        local sp = rawget(hk.DB.profile.specs, pack.spec)
        for k, v in pairs(values) do
            local entry = assert(L.us.ns.SettingEntry(pack.spec, k), "no setting " .. k)
            assert(hk.Engine.SetSetting(sp, entry, L.us.ns.PackID(content.PACK), v))
        end
        hk:SettingsChanged()
        local run = loop.run(L, 1, { duration = 40 }, { { H = L.us } })
        local seq = {}
        for n = 1, #run.pressed do
            local k = run.pressed[n]
            if k == "summon_hawk" or k == "arcane_shot" then
                seq[#seq + 1] = k
            end
        end
        assert.are.same({}, L.us.errors)
        return run.pressedBy, seq
    end
    -- Marksmanship's build has no Summon Hawk (wowsims's kit): this one knows it, as a player who trained it
    local MM = setmetatable({
        character = function()
            hw.BeastMasteryTurret.character() -- its IDS: Summon Hawk's ranks
            local c = hw.MarksmanshipTurret.character()
            for _, id in ipairs(hw.BeastMasteryTurret.IDS.summon_hawk) do
                c.known[#c.known + 1] = id
            end
            return c
        end,
    }, { __index = hw.MarksmanshipTurret })

    it("Marksmanship Turret, Use Summon Hawk on: hawk, hawk, Arcane Shot, looping", function()
        local by, seq = fight(MM, { use_summon_hawk = true })
        assert.is_true((by.summon_hawk or 0) >= 4, "hawks " .. tostring(by.summon_hawk))
        local H3 = { "summon_hawk", "summon_hawk", "arcane_shot" }
        assert.are.same({ H3, H3 }, { { seq[1], seq[2], seq[3] }, { seq[4], seq[5], seq[6] } })
    end)

    it("Marksmanship Turret, Use Summon Hawk on and Use Arcane Shot off: Summon Hawk alone", function()
        local by = fight(MM, { use_summon_hawk = true, use_arcane_shot = false })
        assert.is_true((by.summon_hawk or 0) > 0)
        assert.is_nil(by.arcane_shot)
    end)

    it("Beast Mastery Turret, Use Summon Hawk off: never Summon Hawk", function()
        local by = fight(hw.BeastMasteryTurret, { use_summon_hawk = false })
        assert.is_nil(by.summon_hawk)
        assert.is_true((by.arcane_shot or 0) > 0)
    end)
end)
