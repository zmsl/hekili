-- tests/Forever/apl_thresholds_spec.lua (LibHiddenValues integration design 3.1-3.4, lane B7 part 1): the compiler's
-- harvest of APL thresholds. ns.AplThresholds (Engine/Sim/AplThresholds.lua) turns a condition's comparisons of a known
-- token with a number literal into { key, kind, n } records; Hekili:LoadScript keeps them on the script (`Bands`),
-- scripts:PackBands unions them over a priority, and the active priority's go to the belief's def as
-- def.bandPoints[powerType] = { points, deficit, pct } at a new def.bandGen. Over the point cap a resource sends no
-- points and the priority's editor shows a warning line. Nothing in the belief reads them yet (part 2).
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

local RAGE = 1 -- Enum.PowerType.Rage
local RES = { energy = true, mana = true, rage = true }

local H, scan

local function boot()
    H = headless.new({ character = ww.character(), pack = ww.PACK })
    assert.are.same({}, H.loadErrors)
    scan = H.ns.AplThresholds
end

-- the records of `cond` as { key, kind, n } rows
local function rows(cond)
    local out = {}
    local n = scan(cond, RES, out)
    assert.are.equal(#out, n)
    local r = {}
    for i, rec in ipairs(out) do
        r[i] = { rec.key, rec.kind, rec.n }
    end
    return r
end

local OPS = {
    [">="] = function(a, b)
        return a >= b
    end,
    [">"] = function(a, b)
        return a > b
    end,
    ["<"] = function(a, b)
        return a < b
    end,
    ["<="] = function(a, b)
        return a <= b
    end,
    ["="] = function(a, b)
        return a == b
    end,
    ["!="] = function(a, b)
        return a ~= b
    end,
}
local FLIP = { [">="] = "<=", [">"] = "<", ["<"] = ">", ["<="] = ">=", ["="] = "=", ["!="] = "!=" }

describe("the APL threshold harvest", function()
    setup(boot)

    describe("ns.AplThresholds: strings to records", function()
        it("points: <res>, .current, .actual, by the operator rule", function()
            assert.are.same({ { "rage", "points", 40 } }, rows("rage>=40"))
            assert.are.same({ { "rage", "points", 40 } }, rows("rage.current<40"))
            assert.are.same({ { "rage", "points", 41 } }, rows("rage.actual>40"))
            assert.are.same({ { "rage", "points", 41 } }, rows("rage<=40"))
            assert.are.same({ { "mana", "points", 500 }, { "mana", "points", 501 } }, rows("mana=500"))
            assert.are.same({ { "mana", "points", 500 }, { "mana", "points", 501 } }, rows("mana!=500"))
        end)

        it("a fractional literal: ceil, under every ordering operator; = and != never bound a whole value", function()
            for _, op in ipairs({ ">=", ">", "<", "<=" }) do
                assert.are.same({ { "energy", "points", 41 } }, rows("energy" .. op .. "40.5"), op)
            end
            assert.are.same({}, rows("energy=40.5"))
            assert.are.same({}, rows("energy!=40.5"))
        end)

        it("<number><op><token> reads as the token compared the other way", function()
            assert.are.same({ { "rage", "points", 40 } }, rows("40<=rage"))
            assert.are.same({ { "rage", "points", 41 } }, rows("40<rage"))
            assert.are.same({ { "rage", "deficit", 19 } }, rows("20<=rage.deficit"))
        end)

        it("a comparison always true or never true sends nothing", function()
            assert.are.same({}, rows("rage>=0"))
            assert.are.same({}, rows("rage.deficit>=0"))
            assert.are.same({ { "rage", "points", 1 } }, rows("rage=0")) -- `=0` is "not at least 1"
        end)

        it("deficit: n with the point max - n, the operator rule mirrored", function()
            assert.are.same({ { "energy", "deficit", 29 } }, rows("energy.deficit>=30"))
            assert.are.same({ { "energy", "deficit", 30 } }, rows("energy.deficit>30"))
            assert.are.same({ { "energy", "deficit", 29 } }, rows("energy.deficit<30"))
            assert.are.same({ { "energy", "deficit", 30 } }, rows("energy.deficit<=30"))
            assert.are.same({ { "energy", "deficit", 29 }, { "energy", "deficit", 30 } }, rows("energy.deficit=30"))
            assert.are.same({ { "energy", "deficit", 30 } }, rows("energy.deficit>30.5"))
            assert.are.same({ { "energy", "deficit", 0 } }, rows("energy.deficit>0")) -- at max
        end)

        -- the shipped priorities read the band's floor (`lo`, what press gates read; design 1.1): the same value as
        -- the bare token
        it("the band's floor: <res>.lo is points, <res>.pct_lo is pct", function()
            assert.are.same({ { "energy", "points", 40 } }, rows("energy.lo>=40"))
            assert.are.same({ { "rage", "points", 74 } }, rows("rage.lo<=73"))
            assert.are.same({ { "mana", "points", 2600 } }, rows("mana.lo<2600"))
            assert.are.same({ { "mana", "pct", 30 } }, rows("mana.pct_lo<30"))
            assert.are.same({}, rows("pet.energy.lo>=40"))
        end)

        -- X3 (translator rule 29): an at-most read on the ceiling watches the same point as on the floor (the bar
        -- deciding `x<=N` is "at least N+1" on either bound), so the point cap counts it once
        it("the band's ceiling: <res>.hi is points, <res>.pct_hi is pct, at the floor's points", function()
            assert.are.same(rows("rage.lo<=73"), rows("rage.hi<=73"))
            assert.are.same({ { "rage", "points", 41 } }, rows("40>=rage.hi"))
            assert.are.same({ { "mana", "points", 2600 } }, rows("mana.hi<2600"))
            assert.are.same({ { "mana", "pct", 30 } }, rows("mana.pct_hi<30"))
            assert.are.same({}, rows("pet.energy.hi<=40"))
        end)

        it("pct: <res>.pct and .percent, the literal as written", function()
            assert.are.same({ { "mana", "pct", 35 } }, rows("mana.pct<35"))
            assert.are.same({ { "mana", "pct", 33.3 } }, rows("mana.percent>=33.3"))
        end)

        it("health: the player's and the target's percent, and target.time_to_pct_<N>", function()
            assert.are.same({ { "health", "pct", 35 } }, rows("health.pct<35"))
            assert.are.same({ { "health", "pct", 50 } }, rows("health.percent>50"))
            assert.are.same({ { "target.health", "pct", 20 } }, rows("target.health.pct<20"))
            assert.are.same({ { "target.health", "pct", 20 } }, rows("target.health.percent<=20"))
            assert.are.same({ { "target.health", "pct", 20.5 } }, rows("target.health_pct<20.5"))
            assert.are.same({ { "target.health", "pct", 35 } }, rows("target.time_to_pct_35>2"))
        end)

        it("aura records for lane C4: stacks and seconds left, the literal as written", function()
            assert.are.same({ { "buff.aura_a.stack", "aura", 3 } }, rows("buff.aura_a.stack>=3"))
            assert.are.same({ { "debuff.aura_b.stack", "aura", 5 } }, rows("debuff.aura_b.stack<5"))
            assert.are.same({ { "buff.aura_a.remains", "aura", 2.5 } }, rows("buff.aura_a.remains<2.5"))
            assert.are.same({ { "debuff.aura_b.remains", "aura", 4 } }, rows("4>debuff.aura_b.remains"))
            assert.are.same({ { "dot.aura_c.remains", "aura", 3 } }, rows("dot.aura_c.remains<=3"))
        end)

        it("every leaf: & and | at any depth, a leading ! and outer parentheses stripped, spaces ignored", function()
            assert.are.same({
                { "energy", "points", 40 },
                { "mana", "pct", 35.5 },
                { "rage", "points", 21 },
                { "health", "pct", 20 },
            }, rows("!(energy>=40|buff.aura_a.up)&((mana.pct<35.5))&rage>20|!(health.pct < 20)"))
            assert.are.same({ { "energy", "points", 40 } }, rows(" energy >= 40 "))
        end)

        it("whole names only, and never an expression", function()
            for _, c in ipairs({
                "pet.health.pct<50",
                "pet.energy>=40",
                "energyx>=40",
                "focus>=40", -- not one of the resources passed
                "energy>=action.spender_a.cost+10",
                "energy+energy.regen*gcd>60",
                "energy>=40+x",
                "energy.max>100",
                "energy.regen>10",
                "energy.time_to_max<2",
                "variable.energy_ok>5",
                "health>5000", -- bare health: no points on health
                "health.current<5",
                "target.health.current<5",
                "cooldown.spell_a.remains<2",
                "buff.aura_a.up",
                "min:target.health.pct", -- a target_if: no comparison
                "energy>=",
                "energy>=4e",
                "",
            }) do
                assert.are.same({}, rows(c), c)
            end
            local out = {}
            assert.are.equal(0, scan(nil, RES, out))
            assert.are.equal(0, scan(42, RES, out))
            assert.are.same({}, out)
        end)

        it("appends to `out` and returns the count it added", function()
            local out = { "kept" }
            assert.are.equal(2, scan("rage>=10&mana.pct<5", RES, out))
            assert.are.equal(3, #out)
            assert.are.equal("kept", out[1])
        end)

        -- every comparison of a power value x in 0..max is a function of the bars' answers x >= p (deficit: p = max - n):
        -- two values with the same answers compare alike, so the bars decide the condition exactly
        it("exact: every operator, both orders, whole and fractional literals, points and deficit", function()
            local MAX = 20
            for _, kind in ipairs({ "points", "deficit" }) do
                for op, f in pairs(OPS) do
                    for _, N in ipairs({ 0, 1, 5, 5.5, 19, 20 }) do
                        local tok = kind == "points" and "rage" or "rage.deficit"
                        for _, cond in ipairs({ tok .. op .. N, N .. FLIP[op] .. tok }) do
                            local out = {}
                            scan(cond, RES, out)
                            local bars = {}
                            for _, r in ipairs(out) do
                                assert.are.equal(kind, r.kind, cond)
                                bars[#bars + 1] = kind == "points" and r.n or MAX - r.n
                            end
                            local seen = {}
                            for x = 0, MAX do
                                local key = ""
                                for _, p in ipairs(bars) do
                                    key = key .. (x >= p and "1" or "0")
                                end
                                local v = kind == "points" and x or MAX - x
                                local truth = f(v, N)
                                if seen[key] == nil then
                                    seen[key] = truth
                                end
                                assert.are.equal(seen[key], truth, cond .. " at " .. x)
                            end
                        end
                    end
                end
            end
        end)
    end)
end)

describe("the active priority's bands", function()
    local VSI, PACK = nil, ww.PACK
    local WARN =
        "This priority compares %s with %d exact values; Hekili can watch %d. Those conditions use the nearest 1%% instead."

    before_each(function()
        boot()
        VSI = H.ns.VirtualStateInternal
    end)

    local function parse(text)
        local lines = H.Hekili:ParseActionList(text, true) -- its warnings (an unknown test aura) do not matter here
        for _, l in ipairs(lines) do
            l.enabled = true
        end
        return lines
    end

    -- pack `name`'s default list from simc lines, loaded as an options edit does (a full LoadScripts)
    local function install(name, text)
        H.Hekili.DB.profile.packs[name].lists = { precombat = {}, default = parse(text) }
        H.Hekili:LoadScripts()
    end

    local function lines(literals) -- one line per rage literal
        local out = {}
        for _, n in ipairs(literals) do
            out[#out + 1] = "actions+=/berserker_stance,if=rage>=" .. n
        end
        return table.concat(out, "\n")
    end

    -- the priority editor's warning line for pack `name` (Options.lua, beside the import warning)
    local function warningNode(name)
        H.Hekili:EmbedPackOptions()
        local found
        local function walk(t, depth)
            if found or depth > 8 or type(t) ~= "table" then
                return
            end
            for k, v in pairs(t) do
                if k == name and type(v) == "table" and v.args and v.args.profile then
                    found = v.args.profile.args
                    return
                end
                walk(v, depth + 1)
            end
        end
        walk(H.Hekili.Options.args, 0)
        return assert(found and found.bandWarning, "no bandWarning node for " .. name), found.importWarning
    end

    it("LoadScripts: each script keeps its records, the pack's union goes to def at a new generation", function()
        local gen = VSI.def.bandGen
        install(
            PACK,
            "actions+=/berserker_stance,if=rage>=40&target.health.pct<20\n"
                .. "actions+=/berserker_stance,if=rage>=40&rage.deficit>=30&rage.pct<33.5&rage.pct<50\n"
                .. "actions+=/variable,name=v,value=rage>60\n"
                .. "actions+=/berserker_stance,if=buff.aura_a.stack>2&health.pct<35\n"
                .. "actions+=/sequence,name=x:bloodrage,if=rage<=24:berserker_stance"
        )
        local DB = H.Hekili.Scripts.DB
        assert.are.same(
            { { key = "rage", kind = "points", n = 40 }, { key = "target.health", kind = "pct", n = 20 } },
            DB[PACK .. ":default:1"].Bands
        )
        -- whole pct, health and aura: no point; a sequence member's own if= counts
        local want = { points = { 25, 40, 61 }, deficit = { 29 }, pct = { 33.5 } }
        assert.are.same({ rage = want }, H.Hekili.Scripts:PackBands(PACK))
        assert.are.same({ [RAGE] = want }, VSI.def.bandPoints)
        assert.are_not.equal(gen, VSI.def.bandGen)
        assert.is_nil(H.Hekili.Scripts:BandWarning(PACK))
    end)

    -- (lane aura-stacks, L2023) a player buff's stack literals go to the belief as edges: N and N + 1 each (the pair
    -- decides every comparison of a whole count), sorted and distinct, by the aura's own key; a target debuff's, a
    -- seconds read and an aura the spec does not know send none
    it("the stack edges of the player's buffs go to def.bandStacks by aura key, N and N + 1 each", function()
        local gen = VSI.def.bandGen
        install(
            PACK,
            "actions+=/berserker_stance,if=buff.flurry.stack=3\n"
                .. "actions+=/berserker_stance,if=buff.flurry.stack>=1.5&rage>=40\n"
                .. "actions+=/berserker_stance,if=debuff.sunder_armor.stack<5&buff.flurry.remains<2\n"
                .. "actions+=/berserker_stance,if=buff.no_such_aura.stack>2"
        )
        local _, stacks = H.Hekili.Scripts:PackBands(PACK)
        assert.are.same({ flurry = { 2, 3, 4 } }, stacks)
        assert.are.same({ flurry = { 2, 3, 4 } }, VSI.def.bandStacks)
        assert.are_not.equal(gen, VSI.def.bandGen)
        assert.are.same({ 40 }, VSI.def.bandPoints[RAGE].points) -- the power points unchanged beside them
        install(PACK, "actions+=/berserker_stance,if=rage>=40")
        assert.are.same({}, VSI.def.bandStacks)
    end)

    -- (aura-stacks review m1) at the def, an alias key resolves to the tracked aura's own key, and a class aura the
    -- build does not track is dropped
    it("def.bandStacks takes an alias by the tracked aura's key and drops an untracked class aura", function()
        local auras = H.Hekili.Class.auras
        auras.flurry_alias = auras.flurry -- an alias: the same record, its own key "flurry"
        auras.untracked_proc = { key = "untracked_proc" } -- known to the class, no ID: not in the build's def
        install(
            PACK,
            "actions+=/berserker_stance,if=buff.flurry_alias.stack=3\n"
                .. "actions+=/berserker_stance,if=buff.untracked_proc.stack=2"
        )
        auras.flurry_alias, auras.untracked_proc = nil, nil
        assert.are.same({ flurry = { 3, 4 } }, VSI.def.bandStacks)
    end)

    it("one entry loaded outside a full load sends the pack's points again", function()
        install(PACK, "actions+=/berserker_stance,if=rage>=40\nactions+=/berserker_stance,if=rage>=50")
        local gen = VSI.def.bandGen
        local e = H.Hekili.DB.profile.packs[PACK].lists.default[2]
        e.criteria = "rage>=55"
        H.Hekili:LoadScript(PACK, "default", 2)
        assert.are.equal(gen + 1, VSI.def.bandGen)
        assert.are.same({ 40, 55 }, VSI.def.bandPoints[RAGE].points)
        e.action, e.var_name, e.value, e.criteria = "variable", "v", "rage>70", nil -- a stock variable: the same path
        H.Hekili:LoadScript(PACK, "default", 2)
        assert.are.same({ 40, 71 }, VSI.def.bandPoints[RAGE].points)
        -- marked pure=1, the pack's pure map changes: LoadScript reloads every line of the pack and returns early
        e.pure, e.value = 1, "rage>80"
        gen = VSI.def.bandGen
        H.Hekili:LoadScript(PACK, "default", 2)
        assert.is_truthy(H.Hekili.Scripts.PackInfo[PACK].pure.v) -- the pure path ran
        assert.are.same({ 40, 81 }, VSI.def.bandPoints[RAGE].points)
        assert.are.equal(gen + 1, VSI.def.bandGen)
    end)

    it("a switched-off entry declares no threshold", function()
        install(PACK, "actions+=/berserker_stance,if=rage>=40\nactions+=/berserker_stance,if=rage>=77")
        H.Hekili.DB.profile.packs[PACK].lists.default[2].enabled = false
        H.Hekili:LoadScripts()
        assert.are.same({ rage = { points = { 40 }, deficit = {}, pct = {} } }, H.Hekili.Scripts:PackBands(PACK))
        assert.are.same({ 40 }, VSI.def.bandPoints[RAGE].points)
    end)

    it("over the cap: no points for that resource, and the editor warns; at the cap: exact, no warning", function()
        local cap = H.ns.APL_POINT_CAP
        assert.are.equal(8, cap)
        local node, imp = warningNode(PACK)
        install(PACK, lines({ 11, 12, 13, 14, 15, 16, 17, 18, 19 }))
        assert.are.equal(9, #H.Hekili.Scripts:PackBands(PACK).rage.points)
        assert.is_nil(VSI.def.bandPoints[RAGE])
        local text = WARN:format("rage", 9, cap)
        assert.are.equal(text, H.Hekili.Scripts:BandWarning(PACK))
        assert.are.equal(text, node.name())
        assert.is_false(node.hidden())
        assert.is_not_nil(node.image) -- the import warning's icon, beside it
        assert.are.same({ imp.image, imp.imageCoords, imp.fontSize }, { node.image, node.imageCoords, node.fontSize })
        install(PACK, lines({ 11, 12, 13, 14, 15, 16, 17, 18 }))
        assert.are.same({ 11, 12, 13, 14, 15, 16, 17, 18 }, VSI.def.bandPoints[RAGE].points)
        assert.is_nil(H.Hekili.Scripts:BandWarning(PACK))
        assert.is_true(node.hidden())
    end)

    it('a priority name with no pack (the options\' "(none)") sends nothing and creates no pack', function()
        H.Hekili.Scripts:ApplyBands("(none)")
        assert.are.same({}, VSI.def.bandPoints)
        assert.is_nil(H.Hekili.Scripts:BandWarning("(none)"))
        assert.is_nil(rawget(H.Hekili.DB.profile.packs, "(none)"))
    end)

    it("follows the active priority: a change of priority sends the new one's, another's edit sends nothing", function()
        install(PACK, "actions+=/berserker_stance,if=rage>=40")
        local hk = H.Hekili
        local mine = {}
        for k, v in pairs(hk.DB.profile.packs[PACK]) do
            mine[k] = v
        end
        mine.builtIn = false
        hk.DB.profile.packs.Mine = mine
        install("Mine", "actions+=/berserker_stance,if=rage>=70")
        assert.are.same({ 40 }, VSI.def.bandPoints[RAGE].points) -- Mine is not active
        local gen = VSI.def.bandGen
        hk:LoadScript("Mine", "default", 1)
        assert.are.equal(gen, VSI.def.bandGen)
        hk.DB.profile.specs[ww.SPEC].package = "Mine"
        assert(headless.cycle(H, H.ctl.now + 0.2))
        assert.are.same({ 70 }, VSI.def.bandPoints[RAGE].points)
        gen = VSI.def.bandGen
        assert(headless.cycle(H, H.ctl.now + 0.4))
        assert.are.equal(gen, VSI.def.bandGen) -- no new generation while the priority stands
    end)

    it("a spec change builds the belief with the new active priority's points, before any update", function()
        install(PACK, "actions+=/berserker_stance,if=rage>=40")
        local hk = H.Hekili
        local mine = {}
        for k, v in pairs(hk.DB.profile.packs[PACK]) do
            mine[k] = v
        end
        mine.builtIn = false
        hk.DB.profile.packs.Mine = mine
        install("Mine", "actions+=/berserker_stance,if=rage>=70")
        hk.DB.profile.specs[ww.SPEC].package = "Mine"
        local built
        local build = H.ns.VirtualState.Build
        H.ns.VirtualState.Build = function(def, ...)
            built = def.bandPoints[RAGE] and def.bandPoints[RAGE].points
            return build(def, ...)
        end
        hk:SpecializationChanged()
        H.ns.VirtualState.Build = build
        assert.are.same({ 70 }, built)
    end)

    it("the editor names the resource by the client's power name when it has one, else by its key", function()
        local node = warningNode(PACK)
        install(PACK, lines({ 11, 12, 13, 14, 15, 16, 17, 18, 19 }))
        local G = H.env -- the addon's globals (headless.lua runs every file in it)
        G.RAGE = "Wut"
        local named = node.name()
        G.RAGE = nil
        local keyed = node.name()
        assert.are.equal(WARN:format("Wut", 9, 8), named)
        assert.are.equal(WARN:format("rage", 9, 8), keyed)
    end)
end)

-- (design 3.4) every built-in priority stays within the band library's points per resource, so none warns or loses its
-- points; and the harvest finds the shipped priorities' resource reads (their `.lo` floor) at all
describe("the shipped priorities", function()
    local WORLDS = {
        { "Forever.helpers.druid_loop_world", "Feral" },
        { "Forever.helpers.hunter_world", "Survival" },
        { "Forever.helpers.mage_world", "Arcane" },
        { "Forever.helpers.paladin_world", "Retribution" },
        { "Forever.helpers.priest_world", "Shadow" },
        { "Forever.helpers.rogue_world", "Combat" },
        { "Forever.helpers.shaman_world", "Enhancement" },
        { "Forever.helpers.warlock_world", "Affliction" },
        { "Forever.helpers.warrior_world" },
    }

    it("each built-in priority compares each resource with at most the cap of exact values", function()
        local over, found, packs = {}, {}, 0
        for _, w in ipairs(WORLDS) do
            local M = require(w[1])
            local C = w[2] and M[w[2]] or M
            local HH = headless.new({ character = C.character(), pack = C.PACK })
            assert.are.same({}, HH.loadErrors)
            for name, data in pairs(HH.Hekili.DB.profile.packs) do
                if data.builtIn then
                    packs = packs + 1
                    for key, e in pairs(HH.Hekili.Scripts:PackBands(name)) do
                        local n = HH.ns.AplPointCount(e)
                        found[key] = true
                        if n > HH.ns.APL_POINT_CAP then
                            over[#over + 1] = name .. " " .. key .. " " .. n
                        end
                    end
                    assert.is_nil(HH.Hekili.Scripts:BandWarning(name), name)
                end
            end
        end
        assert.is_true(packs > 9)
        assert.are.same({}, over)
        for _, key in ipairs({ "rage", "energy", "mana" }) do
            assert.is_true(found[key], key .. ": no shipped priority's threshold harvested")
        end
    end)
end)
