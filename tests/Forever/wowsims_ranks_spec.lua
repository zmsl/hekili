-- tests/Forever/wowsims_ranks_spec.lua (RP-H): a replay world knows the ranks its log's character cast. The a4bb logs
-- cast trainer ranks (Shadow Bolt 11661, Heroic Strike 11567), the ab0f ones the book's top ranks; ws.learn(token, spec)
-- drops every rank above the highest one the log casts, keyed on the ability set (no class or spell named in the helper).
local ws = require("Forever.helpers.wowsims")
local replay = require("Game.harness.replay")

-- The world's top known rank (at level 60, under `learn`) of the ability holding spell `id`, and its rank count: the
-- ability's id then copies, lowest rank first.
local index = {} -- token -> { [spell id] = its ability's rank ids }
local function top(token, id, learn)
    if not index[token] then
        index[token] = {}
        local set = require("Forever.helpers.engine").abilitySet(token).abilities
        local skip = {}
        for key in pairs(ws.NOT_A_LADDER) do
            skip[set[key] or false] = true
        end
        for _, a in pairs(set) do
            local ids = { a.id }
            for _, c in ipairs(type(a.copy) == "table" and a.copy or { a.copy }) do
                ids[#ids + 1] = c
            end
            if skip[a] then
                ids = {}
            end
            for _, x in ipairs(ids) do
                index[token][x] = ids
            end
        end
    end
    local ids = index[token][id]
    if ids then
        local best
        for _, r in ipairs(ids) do
            if (learn[r] or 1) <= 60 then
                best = r
            end
        end
        return best, #ids
    end
end

local function line(id)
    return ("[1.00] [Affliction (#1)] Casting {SpellID: %d} (Cost = 370.000, Cast Time = 3s, GCD = 1.5s, Effective Time = 3s) APL: x 1"):format(
        id
    )
end

describe("wowsims replay ranks", function()
    it("a log that casts a trainer rank leaves the book ranks above it unknown", function()
        local learn = ws.logRanks("WARLOCK", line(11661), ws.learn("WARLOCK"))
        assert.equal(11661, (top("WARLOCK", 11661, learn)))
        assert.equal(11661, (top("WARLOCK", 25307, learn)))
    end)

    it("a log that casts the top rank changes nothing", function()
        local base, learn = ws.learn("WARLOCK"), ws.logRanks("WARLOCK", line(25307), ws.learn("WARLOCK"))
        for id, level in pairs(base) do
            assert.equal(level, learn[id], id)
        end
        assert.equal(25307, (top("WARLOCK", 25307, learn)))
    end)

    for token, specs in pairs({
        WARLOCK = {
            "warlock_affliction",
            "warlock_sm_ruin",
            "warlock_demonology",
            "warlock_shadow_brand",
            "warlock_destruction",
        },
        WARRIOR = { "warrior_arms", "warrior_fury", "warrior_fury_2h", "warrior_protection" },
    }) do
        for _, spec in ipairs(specs) do
            it(spec .. ": every rank its log casts is the world's top known rank", function()
                local learn, n = ws.learn(token, spec), 0
                for _, e in ipairs(replay.parse(ws.log(spec)).ev) do
                    if e.kind == "casting" and e.id then
                        local best, ranks = top(token, e.id, learn)
                        if ranks and ranks > 1 then
                            n = n + 1
                            assert.equal(best, e.id, "cast " .. e.id)
                        end
                    end
                end
                assert.is_true(n > 0)
            end)
        end
    end
end)

describe("wowsims replay ranks on the pinned logs", function()
    -- a checked-in log still on the OLD pin (ab0f) casts the book's top ranks: trimming moves no world. A log at NEW
    -- (a4bb, trainer ranks) trims by design; the cases above check it keeps every rank the log casts.
    local ex = assert(loadfile("tools/wowsims/export.lua"))()
    for token, specs in pairs({
        WARLOCK = {
            "warlock_affliction",
            "warlock_sm_ruin",
            "warlock_demonology",
            "warlock_shadow_brand",
            "warlock_destruction",
        },
        WARRIOR = { "warrior_arms", "warrior_fury", "warrior_fury_2h", "warrior_protection" },
    }) do
        for _, spec in ipairs(specs) do
            it(spec .. ": the log's ranks drop nothing the unlogged world knew (OLD pin)", function()
                if ex.pin(spec) ~= ex.OLD_PIN then
                    -- a NEW-pin log's ranks are not claimed to drop nothing: the check is only for OLD-pin logs
                    return pending("pinned at NEW: the OLD-pin rank check does not apply")
                end
                local base, learn = ws.learn(token), ws.learn(token, spec)
                for id, level in pairs(base) do
                    assert.equal(level, learn[id], id)
                end
            end)
        end
    end
end)
