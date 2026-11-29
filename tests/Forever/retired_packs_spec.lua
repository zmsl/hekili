-- tests/Forever/retired_packs_spec.lua (wowsims packs plan, docs/superpowers/plans/2026-10-19-wowsims-packs.md,
-- Task 1): a built-in pack the class retires (kit:RetirePacks) leaves a saved profile at RestoreDefaults, and a spec
-- that chose it falls back to its default priority; a user's own pack of that name stays.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

describe("retired built-in packs", function()
    it("are dropped from the profile and their specs return to the default priority", function()
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        local hk = H.Hekili
        local p = hk.DB.profile
        local id = hk.State.spec.id
        p.packs["Retired Test"] = { builtIn = true, spec = id, version = 1, date = 1, lists = {}, profile = "" }
        p.packs["Mine Test"] = { builtIn = false, spec = id, version = 1, date = 1, lists = {}, profile = "" }
        p.specs[id].package = "Retired Test"
        hk.Class.retiredPacks["Retired Test"] = true
        hk.Class.retiredPacks["Mine Test"] = true
        hk:RestoreDefaults()
        assert.is_nil(rawget(p.packs, "Retired Test"))
        assert.is_not_nil(rawget(p.packs, "Mine Test")) -- not built in: the user's
        assert.are.equal(hk.Class.specs[id].options.package, p.specs[id].package)
        local lines = {}
        hk.Print = function(_, m)
            lines[#lines + 1] = m
        end
        hk.Notify = function() end
        H.RunTimers(H.ctl.now + 6) -- the login notice: retired, not "updated"
        local said = table.concat(lines, "\n")
        assert.is_truthy(said:find("Retired Test|r priority was retired", 1, true), said)
        assert.is_falsy(said:find("Retired Test|r priority was updated", 1, true), said)
    end)

    it("runs RestoreDefaults once at login, and a saved retired pack still leaves by the end of it", function()
        local calls = 0
        local saved = {
            profiles = {
                Default = {
                    packs = { Arms = { builtIn = true, spec = 71, version = 1, date = 1, lists = {}, profile = "" } },
                },
            },
        }
        local H = headless.new({
            character = ww.character(),
            pack = ww.PACK,
            saved = saved,
            beforeLogin = function(core)
                local restore = core.RestoreDefaults
                core.RestoreDefaults = function(...)
                    calls = calls + 1
                    return restore(...)
                end
            end,
        })
        assert.are.same({}, H.loadErrors)
        assert.are.equal(1, calls)
        assert.is_nil(rawget(H.Hekili.DB.profile.packs, "Arms"))
        assert.is_not_nil(rawget(H.Hekili.DB.profile.packs, ww.PACK)) -- the one call is the one that decodes
    end)

    it("is a kit method the content calls", function()
        local engine = require("Forever.helpers.engine")
        local env = engine.load("WARRIOR")
        env.class.kit:RetirePacks({ "Old A", "Old B" })
        assert.is_true(env.class.retiredPacks["Old A"] and env.class.retiredPacks["Old B"])
    end)
end)

-- A spec's default is the package its NewClass entry names; a valid saved choice wins; the order the built-ins decode
-- in (pairs over class.packs) never matters. The test drives that order itself: RestoreDefaults' pairs() is the
-- harness env's, so over class.packs it walks the given names first, then the rest.
describe("a spec's default priority with two built-in packs", function()
    local SECOND = "Second (test)"

    -- A fresh profile: every built-in decodes in one RestoreDefaults, the spec holding its AceDB default.
    local function fresh(order, saved)
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        local hk, p = H.Hekili, H.Hekili.DB.profile
        local id = hk.State.spec.id
        local def = hk.Class.specs[id].options.package
        local packs = hk.Class.packs
        packs[SECOND] = packs[def]
        for name in pairs(packs) do
            p.packs[name] = nil
        end
        p.specs[id].package = saved or def
        local names = {}
        for _, n in ipairs(order) do
            names[#names + 1] = n == "default" and def or SECOND
        end
        for name in pairs(packs) do
            if name ~= def and name ~= SECOND then
                names[#names + 1] = name
            end
        end
        local walked = {}
        local envPairs = rawget(H.env, "pairs")
        rawset(H.env, "pairs", function(t)
            if t ~= packs then
                return pairs(t)
            end
            local i = 0
            return function()
                i = i + 1
                local n = names[i]
                if n then
                    walked[#walked + 1] = n
                    return n, packs[n]
                end
            end
        end)
        hk:RestoreDefaults()
        rawset(H.env, "pairs", envPairs)
        assert.are.same(names, walked) -- the decode really followed the given order
        return p.specs[id].package, def
    end

    it("is the NewClass package when the second built-in decodes first", function()
        local got, def = fresh({ "second", "default" })
        assert.are.equal(def, got)
    end)

    it("is the NewClass package when the default decodes first", function()
        local got, def = fresh({ "default", "second" })
        assert.are.equal(def, got)
    end)

    it("keeps a saved choice of another built-in for the spec, in either order", function()
        assert.are.equal(SECOND, (fresh({ "second", "default" }, SECOND)))
        assert.are.equal(SECOND, (fresh({ "default", "second" }, SECOND)))
    end)

    it("repairs a saved choice that names no pack", function()
        local got, def = fresh({ "second", "default" }, "Gone")
        assert.are.equal(def, got)
    end)
end)

-- (1.0.0 settings, review IMP-2) one pass retires the spec's default and another built-in of the spec, so only a custom
-- priority is left: the values set on both reach it in either order the hand-over walks them; none is kept under a
-- name no priority has.
describe("the retire hand-over when the spec's default retires too", function()
    local OTHER, MINE = "Other (test)", "Mine (test)"

    local function gone(ps, keys) -- the keys still holding values
        local out = {}
        for _, k in ipairs(keys) do
            if rawget(ps, k) ~= nil then
                out[#out + 1] = k
            end
        end
        return out
    end

    local function run(order)
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        local hk, p = H.Hekili, H.Hekili.DB.profile
        local id = hk.State.spec.id
        local def = hk.Class.specs[id].options.package
        hk.Class.packs[def] = nil -- the class no longer ships it
        hk.Class.retiredPacks[def], hk.Class.retiredPacks[OTHER] = true, true
        p.packs[def] = { builtIn = true, spec = id, version = 1, date = 1, lists = {}, profile = "" }
        p.packs[OTHER] = { builtIn = true, spec = id, version = 1, date = 1, lists = {}, profile = "" }
        p.packs[MINE] = { builtIn = false, spec = id, version = 1, date = 1, lists = {}, profile = "" }
        local left = {} -- the spec's priorities after the retire
        for name, pk in pairs(p.packs) do
            if type(pk) == "table" and pk.spec == id and name ~= def and name ~= OTHER then
                left[#left + 1] = name
            end
        end
        local sp = p.specs[id]
        sp.package, sp.settingsStore = MINE, 1 -- saved per priority name (store step 1): step 2 moves it onto ids
        local ids = { [def] = H.ns.PackID(def), [OTHER] = H.ns.PackID(OTHER) }
        sp.packSettings = { [def] = { probe_a = 1, probe_c = 5 }, [OTHER] = { probe_b = 2, probe_c = 9 } }
        local first = order == "default" and def or OTHER
        local second = first == def and OTHER or def
        local walked = {}
        local envPairs = rawget(H.env, "pairs")
        rawset(H.env, "pairs", function(t) -- any table holding both retired names: those two first, in the given order
            if type(t) ~= "table" or rawget(t, first) == nil or rawget(t, second) == nil then
                return pairs(t)
            end
            if type(t[first]) == "table" and rawget(t[first], 1) then
                walked[#walked + 1] = first -- the hand-over's table (pack -> { spec id, pack id })
            end
            local keys = { first, second }
            for k in pairs(t) do
                if k ~= first and k ~= second then
                    keys[#keys + 1] = k
                end
            end
            local i = 0
            return function()
                repeat
                    i = i + 1
                until keys[i] == nil or rawget(t, keys[i]) ~= nil
                if keys[i] ~= nil then
                    return keys[i], t[keys[i]]
                end
            end
        end)
        hk:RestoreDefaults()
        rawset(H.env, "pairs", envPairs)
        assert.are.same({ first }, walked) -- the hand-over really walked the given order
        assert.are.same({}, gone(sp.packSettings, { def, OTHER, ids[def], ids[OTHER] }))
        for _, name in ipairs(left) do
            local got = sp.packSettings[H.ns.PackID(name)]
            assert.is_table(got, name)
            assert.are.equal(1, got.probe_a, name)
            assert.are.equal(2, got.probe_b, name)
            assert.is_true(got.probe_c == 5 or got.probe_c == 9, name)
        end
        assert.is_truthy(left[1])
    end

    it("gives both retired priorities' values to the priorities left when the default is walked first", function()
        run("default")
    end)

    it("gives both retired priorities' values to the priorities left when the other is walked first", function()
        run("other")
    end)
end)
