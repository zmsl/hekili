-- tests/Forever/wowsims_pin_spec.lua (wowsims packs plan, Task 2; check_wowsims_pin): every checked-in wowsims log
-- comes from the wowsims/forever commit tools/wowsims/export.lua pins for its spec (M.pin), every recipe has its request and log, and the
-- exporter's pure parts (the talent string, the request) hold. Data: wowsims/forever (MIT).
local ex = assert(loadfile("tools/wowsims/export.lua"))()

local function exists(path)
    local f = io.open(path, "rb")
    if f then
        f:close()
    end
    return f ~= nil
end

local function tmp(text)
    local path = os.tmpname()
    local f = assert(io.open(path, "wb"))
    f:write(text)
    f:close()
    return path
end

local function recipes()
    local out, pipe = {}, assert(io.popen("LC_ALL=C ls tools/wowsims/specs"))
    for file in pipe:lines() do
        out[#out + 1] = file:match("^(.+)%.lua$")
    end
    pipe:close()
    return out
end

local function sh(cmd) -- the command's stdout+stderr and whether it exited 0
    local pipe = assert(io.popen(cmd .. " 2>&1; echo rc=$?"))
    local s = pipe:read("*a")
    pipe:close()
    return s, s:find("rc=0\n$") ~= nil
end

local lua = io.open(".lua/bin/lua", "rb") and ".lua/bin/lua" or "lua5.1"

describe("check_wowsims_pin", function()
    it("finds every recipe's log made at its spec's pinned wowsims commit, beside its request", function()
        for _, spec in ipairs(recipes()) do
            assert.is_true(exists(ex.OUT .. spec .. ".json"), spec)
            local f = assert(io.open(ex.OUT .. spec .. ".log", "rb"), spec)
            local first = f:read("*l")
            f:close()
            assert.are.equal(ex.pin(spec), first:match("^# wowsims (%x+) "), spec)
            assert.are.equal(spec, first:match("^# wowsims %x+ (%S+) "), spec)
        end
    end)

    -- The pin (docs/dev/wowsims-packs.md "The pin", L2339; one slot since 1.2.0, L2337 M11): every spec is at M.PIN or,
    -- until its class lane flips it, at a pin of M.OLD_PINS; an old pin goes (list entry and patch set) with its last spec.
    it("pins every recipe, and only recipes, to the pin or a listed old pin, each with its oracle patch set", function()
        assert.are.equal(40, #ex.PIN)
        assert.is_nil(ex.NEXT_PIN)
        assert.is_nil(ex.NEWEST_PIN)
        local old, used = {}, {}
        for _, pin in ipairs(ex.OLD_PINS) do
            assert.are.equal(40, #pin)
            assert.are_not.equal(ex.PIN, pin)
            old[pin] = true
        end
        local seen = {}
        for _, spec in ipairs(recipes()) do
            local pin = ex.SPEC_PIN[spec]
            assert.is_true(pin == ex.PIN or old[pin] == true, spec)
            assert.are.equal(pin, ex.pin(spec))
            seen[spec], used[pin] = true, true
        end
        for spec in pairs(ex.SPEC_PIN) do
            assert.is_true(seen[spec], spec .. " has no recipe")
        end
        for pin in pairs(old) do
            assert.is_true(used[pin], pin .. ": an old pin no spec is on (drop it and its patch set)")
        end
        -- the oracle patch sets: exactly one per pin in use
        local sets, want = {}, { [ex.PIN:sub(1, 12)] = true }
        for pin in pairs(old) do
            want[pin:sub(1, 12)] = true
        end
        local pipe = assert(io.popen("LC_ALL=C ls tools/wowsims/sim-pin"))
        for name in pipe:lines() do
            if name:match("^%x+$") then
                sets[name] = true
                local f = io.open("tools/wowsims/sim-pin/" .. name .. "/no-cast-end-pick.patch", "rb")
                assert.is_truthy(f, name .. ": no oracle patch")
                f:close()
            end
        end
        pipe:close()
        assert.are.same(want, sets)
        assert.has_error(function()
            ex.pin("no_such_spec")
        end)
    end)

    it("refuses an export from a checkout not at the spec's pin, naming the spec and its pin", function()
        local repo = os.tmpname()
        os.remove(repo)
        assert(
            os.execute(
                ("git init -q %s && git -C %s -c user.name=t -c user.email=t@t commit -q --allow-empty -m x"):format(
                    repo,
                    repo
                )
            ) == 0
        )
        local out, ok = sh(
            ('WOWSIMS=%s %s -e \'loadfile("tools/wowsims/export.lua")().checkout("druid_balance")\''):format(repo, lua)
        )
        local built, builtOk = sh("sh tools/wowsims/sim-pin/build.sh " .. repo)
        os.execute("rm -rf " .. repo)
        assert.is_false(ok)
        assert.is_truthy(out:find("druid_balance", 1, true), out)
        assert.is_truthy(out:find(ex.pin("druid_balance"), 1, true), out)
        assert.is_false(builtOk) -- build.sh: a checkout at no pin of export.lua's has no oracle patch set
        assert.is_truthy(built:find("not at a pin", 1, true), built)
    end)

    it("asks for no execute phase the pin's sim no longer reads (25, 45, 90 gone; 20 and 35 kept)", function()
        assert.is_nil(ex.ENCOUNTER.executeProportion25)
        assert.is_nil(ex.ENCOUNTER.executeProportion45)
        assert.is_nil(ex.ENCOUNTER.executeProportion90)
        assert.are.equal(0.2, ex.ENCOUNTER.executeProportion20)
        assert.are.equal(0.35, ex.ENCOUNTER.executeProportion35)
    end)

    it("sends no target mob type (upstream default target: none since 49333c3997; owner 12-02, L2035)", function()
        assert.is_nil(ex.ENCOUNTER.targets[1].mobType)
    end)

    it("reads a siml recipe's build from the converted <spec>.build.json under M.OUT, not the checkout", function()
        local base = os.tmpname() -- creates an empty file: removed below with the build
        local out = base .. "_" -- M.OUT is a path prefix
        local path = out .. "some_spec.build.json"
        local f = assert(io.open(path, "wb"))
        f:write('{"player":{"class":"ClassHunter","talentsString":"5","equipment":{"items":[{"id":9}]}}}')
        f:close()
        local saved = ex.OUT
        ex.OUT = out
        local ok, req = pcall(ex.request, { name = "Siml", siml = "x" }, "/no/such/checkout", "some_spec")
        ex.OUT = saved
        os.remove(path)
        os.remove(base)
        assert.is_true(ok, tostring(req))
        local p = req.raid.parties[1].players[1]
        assert.are.same({ "Siml", "5", 9 }, { p.name, p.talentsString, p.equipment.items[1].id })
    end)

    -- The hunter builds carry no race, professions, consumables or player buffs: siml.LoadBuild (sim/siml/build.go:25-30,
    -- 54-62) keeps the spec's defaults.siml values for those when the build leaves them unset, and the site does the same
    -- (ui/app/apply_build_files.test.ts). Checked by hand against sim/siml/testdata/builds/hunter_dps_*_weave.json.
    it("fills the keys a siml build leaves unset from the spec's defaults, as siml.LoadBuild does", function()
        local p = { race = "RaceTroll", talentsString = "5" }
        local d = {
            race = "RaceOrc",
            profession1 = "Engineering",
            profession2 = "Blacksmithing",
            consumables = { flaskId = 1 },
            buffs = { greaterBlessingOfKings = true },
            talentsString = "9",
            distanceFromTarget = 25,
        }
        assert.are.equal(p, ex.overDefaults(p, d))
        assert.are.same({
            race = "RaceTroll",
            talentsString = "5",
            profession1 = "Engineering",
            profession2 = "Blacksmithing",
            consumables = { flaskId = 1 },
            buffs = { greaterBlessingOfKings = true },
        }, p)
    end)

    it("takes M.OUT from WOWSIMS_OUT", function()
        local lua = io.open(".lua/bin/lua", "rb") and ".lua/bin/lua" or "lua5.1"
        local pipe = assert(
            io.popen(
                "WOWSIMS_OUT=/tmp/elsewhere/ " .. lua .. [[ -e 'print(loadfile("tools/wowsims/export.lua")().OUT)']]
            )
        )
        local got = pipe:read("*l")
        pipe:close()
        assert.are.equal("/tmp/elsewhere/", got)
    end)

    it("decodes a talent string in its tree file's order: { spell, rank, tree }", function()
        local trees = {
            { talents = { { spellId = 11 }, { spellId = 12 } } },
            { talents = { { spellId = 21 } } },
            { talents = { { spellId = 31 }, { spellId = 32 } } },
        }
        assert.are.same({ { 11, 2, 1 }, { 21, 1, 2 }, { 32, 3, 3 } }, ex.talents("20-1-03", trees))
        assert.are.same({ { 12, 5, 1 } }, ex.talents("05", trees))
        assert.are.same({ { 31, 1, 3 } }, ex.talents("--1", trees))
    end)

    it("builds a seeded one-iteration debug request from a recipe's player, gear and APL", function()
        local gear = tmp('{"items":[{"id":1},{}]}')
        local apl = tmp('{"type":"TypeAPL","priorityList":[]}')
        local req = ex.request({
            name = "Tester",
            apl = apl,
            player = {
                race = "RaceOrc",
                class = "ClassWarrior",
                gear = gear,
                talentsString = "1-2-3",
                specKey = "dpsWarrior",
                options = { classOptions = { startingRage = 50 } },
                profession1 = "Engineering",
                profession2 = "Blacksmithing",
                reactionTimeMs = 100,
                distanceFromTarget = 25,
            },
        }, "")
        os.remove(gear)
        os.remove(apl)
        local p = req.raid.parties[1].players[1]
        assert.are.same({ "Tester", "RaceOrc", "1-2-3", 50, 1 }, {
            p.name,
            p.race,
            p.talentsString,
            p.dpsWarrior.options.classOptions.startingRage,
            p.equipment.items[1].id,
        })
        assert.are.equal("TypeAPL", p.rotation.type)
        assert.are.same({ 1, "101", true }, {
            req.simOptions.iterations,
            req.simOptions.randomSeed,
            req.simOptions.debug,
        })
        assert.are.same({ 180, 63 }, { req.encounter.duration, req.encounter.targets[1].level })
        assert.is_nil(req.raid.tanks) -- not a tank: no tank, no healing model
        assert.is_nil(p.healingModel)
    end)

    it("gives a build without equipment the recipe's gear set, and refuses one with neither", function()
        local bare = tmp('{"player":{"class":"ClassWarlock","talentsString":"1"}}')
        local worn = tmp('{"player":{"class":"ClassWarlock","equipment":{"items":[{"id":7}]}}}')
        local gear = tmp('{"items":[{"id":5},{"id":6}]}')
        local p = ex.request({ name = "Bare", build = bare, gear = gear }, "").raid.parties[1].players[1]
        assert.are.same({ 5, 6, "1" }, { p.equipment.items[1].id, p.equipment.items[2].id, p.talentsString })
        p = ex.request({ name = "Worn", build = worn }, "").raid.parties[1].players[1]
        assert.are.equal(7, p.equipment.items[1].id) -- the build's own, as before
        p = ex.request({ name = "Worn", build = worn, gear = gear }, "").raid.parties[1].players[1]
        assert.are.equal(5, p.equipment.items[1].id) -- the recipe's gear wins
        local ok, err = pcall(ex.request, { name = "Bare", build = bare }, "")
        os.remove(bare)
        os.remove(worn)
        os.remove(gear)
        assert.is_false(ok)
        assert.is_truthy(tostring(err):find("no equipment", 1, true))
    end)

    it("sends a build's greater blessings at the top rank, 2 (ruling R25: the build's 1 is rank 1)", function()
        local build = tmp(
            '{"player":{"equipment":{"items":[]},"buffs":{"greaterBlessingOfWisdom":1,'
                .. '"greaterBlessingOfMight":1,"greaterBlessingOfKings":true}}}'
        )
        local b = ex.request({ name = "B", build = build }, "").raid.parties[1].players[1].buffs
        os.remove(build)
        assert.are.same({ greaterBlessingOfWisdom = 2, greaterBlessingOfMight = 2, greaterBlessingOfKings = true }, b)
    end)

    it("keeps a build's greater blessing of 0 at 0 (off stays off)", function()
        local build = tmp(
            '{"player":{"equipment":{"items":[]},"buffs":{"greaterBlessingOfWisdom":0,"greaterBlessingOfMight":1}}}'
        )
        local b = ex.request({ name = "B", build = build }, "").raid.parties[1].players[1].buffs
        os.remove(build)
        assert.are.same({ greaterBlessingOfWisdom = 0, greaterBlessingOfMight = 2 }, b)
    end)

    it("writes a recipe's vars into the APL's valueVariables, as a build's simple rotation does (R29)", function()
        local apl = tmp(
            '{"valueVariables":[{"name":"Use A","value":{"const":{"val":"true"}}},'
                .. '{"name":"Keep","value":{"cmp":{"op":"OpLt"}}}]}'
        )
        local r = { name = "V", apl = apl, player = { gear = apl, specKey = "rogue" } }
        r.vars = { ["Use A"] = "false" }
        local vv = ex.request(r, "").raid.parties[1].players[1].rotation.valueVariables
        r.vars = nil
        local plain = ex.request(r, "").raid.parties[1].players[1].rotation.valueVariables
        os.remove(apl)
        assert.are.same({ const = { val = "false" } }, vv[1].value)
        assert.are.same({ cmp = { op = "OpLt" } }, vv[2].value) -- a variable the recipe does not name is untouched
        assert.are.same({ const = { val = "true" } }, plain[1].value) -- no vars: the APL as it is
    end)

    it("raises on a recipe vars name the APL lacks (an upstream rename must not fall back to the raw APL)", function()
        local apl = tmp('{"valueVariables":[{"name":"Use A","value":{"const":{"val":"true"}}}]}')
        local r = { name = "V", apl = apl, player = { gear = apl, specKey = "rogue" } }
        r.vars = { ["Use A"] = "false", ["Use Gone"] = "false" }
        local ok, err = pcall(ex.request, r, "")
        os.remove(apl)
        assert.is_false(ok)
        assert.matches("Use Gone", tostring(err), 1, true)
    end)

    -- ROGUE-112 (owner 12-17): a recipe's `aplEdit` (a function of the APL) edits the request's APL after `vars`: the
    -- player settings built into wowsims's own APL as value variables, their defaults wowsims's behaviour
    it("applies a recipe's aplEdit to the request's APL, after its vars", function()
        local apl = tmp('{"valueVariables":[{"name":"Use A","value":{"const":{"val":"true"}}}]}')
        local r = { name = "V", apl = apl, player = { gear = apl, specKey = "rogue" }, vars = { ["Use A"] = "false" } }
        r.aplEditWhy = "test"
        local seen
        r.aplEdit = function(rot)
            seen = rot.valueVariables[1].value.const.val
            rot.valueVariables[#rot.valueVariables + 1] = { name = "Added", value = { const = { val = "0" } } }
        end
        local vv = ex.request(r, "").raid.parties[1].players[1].rotation.valueVariables
        os.remove(apl)
        assert.are.equal("false", seen) -- vars first
        assert.are.same({ name = "Added", value = { const = { val = "0" } } }, vv[2])
    end)

    -- 1.1.0 re-pin (owner L2234 Q2): the siml builds at 09ff1b358c carry upstream's reaction (150-350 ms) and channel clip
    -- (100-250 ms) ranges; a recipe's `timing` keeps today's request values over them (absent keys are not sent: flat).
    it("sends exactly a recipe's timing over its build's reaction and clip ranges", function()
        local build = tmp(
            '{"player":{"equipment":{"items":[]},"reactionTimeMs":150,"reactionTimeMaxMs":350,'
                .. '"channelClipDelayMs":100,"channelClipDelayMaxMs":250}}'
        )
        local p = ex.request(
            { name = "T", build = build, timing = { reactionTimeMs = 100, channelClipDelayMs = 100 } },
            ""
        ).raid.parties[1].players[1]
        local q = ex.request({ name = "T", build = build }, "").raid.parties[1].players[1]
        os.remove(build)
        assert.are.same(
            { 100, nil, 100, nil },
            { p.reactionTimeMs, p.reactionTimeMaxMs, p.channelClipDelayMs, p.channelClipDelayMaxMs }
        )
        assert.are.same(
            { 150, 350, 100, 250 },
            { q.reactionTimeMs, q.reactionTimeMaxMs, q.channelClipDelayMs, q.channelClipDelayMaxMs }
        )
    end)

    it("keeps every recipe timing at its checked-in request's values", function()
        local keys = { "reactionTimeMs", "reactionTimeMaxMs", "channelClipDelayMs", "channelClipDelayMaxMs" }
        local with = {}
        for _, spec in ipairs(recipes()) do
            local r = ex.recipe(spec)
            if r.timing then
                with[#with + 1] = spec
                local f = assert(io.open(ex.OUT .. spec .. ".json", "rb"))
                local p = require("dkjson").decode(f:read("*a")).raid.parties[1].players[1]
                f:close()
                for _, k in ipairs(keys) do
                    assert.are.equal(p[k], r.timing[k], spec .. " " .. k)
                end
            end
        end
        assert.are.same({
            "druid_balance",
            "paladin_holy_shock",
            "paladin_retribution",
            "paladin_retribution_sof",
            "priest_shadow",
            "shaman_elemental",
        }, with)
    end)

    -- Q2's one carve-out: the Hunter builds send Flask of Natural Aggression, which gives its bonus only in its zones at
    -- 09ff1b358c (sim/core/consumables_natural_flasks.go), so the five Hunter recipes send Hyjal Summit's zone (16597).
    it("sends a recipe's zoneId on that request's own encounter (the shared encounter stays zoneless)", function()
        local gear = tmp('{"items":[]}')
        local r = { name = "Z", player = { gear = gear, specKey = "hunter" } }
        local plain = ex.request(r, "")
        r.zoneId = 16597
        local zoned = ex.request(r, "")
        local after = ex.request({ name = "Z", player = { gear = gear, specKey = "hunter" } }, "")
        os.remove(gear)
        assert.are.equal(16597, zoned.encounter.zoneId)
        assert.are.same(ex.ENCOUNTER.targets, zoned.encounter.targets)
        assert.is_nil(plain.encounter.zoneId)
        assert.is_nil(after.encounter.zoneId)
        assert.is_nil(ex.ENCOUNTER.zoneId)
        local zones = {}
        for _, spec in ipairs(recipes()) do
            zones[#zones + 1] = ex.recipe(spec).zoneId and spec .. "=" .. ex.recipe(spec).zoneId or nil
        end
        assert.are.same({
            "hunter_beast_mastery_turret=16597",
            "hunter_marksmanship_turret=16597",
            "hunter_survival=16597",
            "hunter_survival_melee=16597",
            "hunter_survival_turret=16597",
        }, zones)
    end)

    -- 1.2.0 re-pin (Q3 ruling A, L2339): a recipe's `classOptions` sets exactly those keys of the player's class options
    -- over its build's (the Hunter builds carry upstream's missed_weaves 0.1; the five Hunter requests send 0)
    it("sends a recipe's classOptions over its build's class options", function()
        local build = tmp(
            '{"player":{"equipment":{"items":[]},"hunter":{"options":{"classOptions":'
                .. '{"missedWeaves":0.1,"ammo":"ThoriumHeadedArrow"}}}}}'
        )
        local p =
            ex.request({ name = "H", build = build, classOptions = { missedWeaves = 0 } }, "").raid.parties[1].players[1]
        local q = ex.request({ name = "H", build = build }, "").raid.parties[1].players[1]
        os.remove(build)
        assert.are.same({ missedWeaves = 0, ammo = "ThoriumHeadedArrow" }, p.hunter.options.classOptions)
        assert.are.equal(0.1, q.hunter.options.classOptions.missedWeaves)
        local gear = tmp('{"items":[]}')
        local r = ex.request({
            name = "W",
            classOptions = { startingRage = 0 },
            player = { gear = gear, specKey = "dpsWarrior", options = { classOptions = { startingRage = 50 } } },
        }, "")
        os.remove(gear)
        assert.are.equal(0, r.raid.parties[1].players[1].dpsWarrior.options.classOptions.startingRage)
        local with = {}
        for _, spec in ipairs(recipes()) do
            for k, v in pairs(ex.recipe(spec).classOptions or {}) do
                with[#with + 1] = ("%s %s=%s"):format(spec, k, tostring(v))
            end
        end
        assert.are.same({
            "hunter_beast_mastery_turret missedWeaves=0",
            "hunter_marksmanship_turret missedWeaves=0",
            "hunter_survival missedWeaves=0",
            "hunter_survival_melee missedWeaves=0",
            "hunter_survival_turret missedWeaves=0",
            "priest_shadow preShadowform=false", -- 1.3.5: its list casts Shadowform at -60 s (REPIN-135-PRIEST)
        }, with)
    end)

    it("raises on an aplEdit without aplEditWhy (the pack header must name the deviation)", function()
        local apl = tmp("{}")
        local r = { name = "V", apl = apl, player = { gear = apl, specKey = "rogue" }, aplEdit = function() end }
        local ok, err = pcall(ex.request, r, "")
        os.remove(apl)
        assert.is_false(ok)
        assert.matches("aplEdit without aplEditWhy", tostring(err), 1, true)
    end)

    -- L2335: an `aplEdit` must leave wowsims's play unchanged at its defaults; export sims the request with and without
    -- the edit and raises on any difference of the logs' bodies (a stub CLI here: its log echoes the APL's variables)
    it("sims an aplEdit recipe with and without its edit and raises when the logs differ", function()
        local cli = tmp(
            "#!/bin/sh\n# stub wowsimcli: sim --infile I --outfile O\n"
                .. 'n=$(grep -c Added "$3")\n'
                .. 'printf \'{"logs":"[0.00] a\\\\n[1.00] seen %s\\\\nNo available actions x\\\\n"}\' '
                .. '"$n" > "$5"\n'
        )
        os.execute("chmod +x " .. cli)
        local apl = tmp('{"valueVariables":[{"name":"Use A","value":{"const":{"val":"true"}}}]}')
        local r = { name = "V", apl = apl, player = { gear = apl, specKey = "rogue" }, aplEditWhy = "test" }
        local function add(name)
            return function(rot)
                rot.valueVariables[#rot.valueVariables + 1] = { name = name, value = { const = { val = "0" } } }
            end
        end
        r.aplEdit = add("Other") -- a stub log with no "Added": the same play with and without the edit
        local same = { pcall(ex.checkEdit, r, "", "some_spec", cli) }
        r.aplEdit = add("Added") -- the edit shows in the stub's log: the play moved
        local ok, err = pcall(ex.checkEdit, r, "", "some_spec", cli)
        local edit = r.aplEdit
        os.remove(cli)
        os.remove(apl)
        assert.is_true(same[1], tostring(same[2]))
        assert.are.equal(2, same[2]) -- the bodies' line count, noise dropped
        assert.is_false(ok)
        assert.matches("some_spec", tostring(err), 1, true)
        assert.matches("L2335", tostring(err), 1, true)
        assert.are.equal(edit, r.aplEdit) -- the recipe keeps its edit
    end)

    it("makes a tank recipe's player the raid's tank, healed by its healing model (the UI's tank defaults)", function()
        local gear = tmp('{"items":[]}')
        local model = { hps = 2200, cadenceSeconds = 0.4 }
        local req = ex.request({
            name = "Tank",
            tank = true,
            healingModel = model,
            player = { race = "RaceHuman", class = "ClassPaladin", gear = gear, specKey = "protectionPaladin" },
        }, "")
        os.remove(gear)
        assert.are.same({ { type = "Player", index = 0 } }, req.raid.tanks)
        assert.are.same(model, req.raid.parties[1].players[1].healingModel)
        local tanks = ex.recipe("paladin_protection")
        assert.are.same({ true, 2200 }, { tanks.tank, tanks.healingModel.hps })
    end)
end)

-- Every shipped wowsims pack is the translator's output for its checked-in request at its spec's pin (the in-memory
-- twin of `make packs-check`): a translator change that moves a pack fails here until the pack is re-exported.
describe("the shipped wowsims packs #slow", function()
    local apl = require("tools.wowsims.apl")
    for _, spec in ipairs(recipes()) do
        it(spec .. "'s pack is its request's translation", function()
            local path, text = apl.render(spec, ex)
            local f = assert(io.open(path, "rb"))
            local shipped = f:read("*a")
            f:close()
            assert.are.equal(shipped, text)
        end)
    end
end)

-- CN25: Lua 5.1 gives a function about 250 registers; the engine's debug print of a line takes one argument per term
-- occurrence and its recheck one value per time, so a line of thousands of terms (Feral at the re-pin target, its
-- variables inlined) loaded with errors. Every line of every built pack (make_pack's, imports merged in), and of the
-- Feral and Guardian translations at the target (tests/Forever/fixtures/cn25, with and without the idol auras the
-- Druid lane's kit adds), holds at most BOUND term occurrences in its if= or value=.
describe("every pack line within the engine's limits (CN25) #slow", function()
    local apl = require("tools.wowsims.apl")
    local mp = assert(loadfile("tools/make_pack.lua"))("lib")
    local engine = require("Forever.helpers.engine")
    local BOUND = 200
    local FIX = "tests/Forever/fixtures/cn25/"

    -- The most term occurrences of one line of SimC text `simc` (asserting each within BOUND).
    local function worst(name, simc)
        local most = 0
        for line in simc:gmatch("[^\n]+") do
            local cond = line:sub(1, 1) ~= "#" and (line:match(",if=(.*)$") or line:match(",value=(.*)$"))
            local n = cond and apl.terms(cond) or 0
            assert.is_true(n <= BOUND, ("%s: %d terms in %s"):format(name, n, line:sub(1, 80)))
            -- a variable line keeps no if= (an import's guard would make it a stock variable, not a pure one)
            assert.is_falsy(line:find("variable,name=", 1, true) and line:find(",if=", 1, true), line:sub(1, 80))
            most = math.max(most, n)
        end
        return most
    end

    it("in every built pack", function()
        local pipe = assert(io.popen("ls -d src/Hekili_*/APLs"))
        for dir in pipe:lines() do
            for _, p in ipairs(mp.load(dir:match("Hekili_(%a+)"):lower())) do
                worst(p.name, p.simc)
            end
        end
        pipe:close()
    end)

    -- The pack text of spec `spec` at the target (`idols`: the kit's set gains the Druid lane's two idol auras).
    local function target(spec, idols)
        local set = engine.abilitySet
        engine.abilitySet = function(...)
            local s = set(...)
            if idols then
                s.auras.idol_of_ferocity = { key = "idol_of_ferocity", id = 27851, duration = 3600, max_stack = 1 }
                s.auras.idol_of_the_dream = { key = "idol_of_the_dream", id = 446212, duration = 3600, max_stack = 1 }
            end
            return s
        end
        local fx = setmetatable({ OUT = FIX }, { __index = ex })
        if spec == "druid_feral" then
            fx.recipe = function()
                return dofile(FIX .. "druid_feral.lua")
            end
        end
        local ok, _, text = pcall(apl.render, spec, fx)
        engine.abilitySet = set
        assert(ok, _)
        return text
    end

    for _, idols in ipairs({ false, true }) do
        it("in Feral and Guardian at the re-pin target" .. (idols and ", the idol auras known" or ""), function()
            local feral = target("druid_feral", idols)
            assert.is_true(worst("Feral", feral) > 40) -- hoisted: its variables hold the size
            assert.is_truthy(feral:find("\nactions=variable,name=v_", 1, true))
            worst("Guardian", target("druid_guardian", idols))
        end)
    end

    -- The Druid packs as make_pack builds them (imports merged both ways: Feral hosts the Bear lists, Guardian the Cat
    -- lists), with Feral's file replaced by its target translation (`idols`: the kit knows the idol auras).
    local function built(idols)
        local root = os.tmpname()
        os.remove(root)
        assert(os.execute("mkdir -p " .. root .. " && cp src/Hekili_Druid/APLs/* " .. root .. "/") == 0)
        local f = assert(io.open(root .. "/Feral (wowsims.com).simc", "wb"))
        f:write(target("druid_feral", idols))
        f:close()
        local ok, packs = pcall(mp.load, "druid", root .. "/")
        os.execute("rm -r " .. root)
        assert(ok, packs)
        local out = {}
        for _, p in ipairs(packs) do
            out[p.name] = p.simc
        end
        return out
    end

    -- Pack `name` of the built set `packs` loaded in the engine for content `C` of druid_loop_world (`o.form`: the
    -- client's form index, `o.shredding`: Shredding Attacks ranks, `o.tt`: the targettarget answer, `o.known`: spell IDs
    -- known besides the content's own), a level 60 target
    -- in melee, in combat, energy fixed at 100. Asserts the pack loads and runs with no error (`o.allow`: a pattern of
    -- errors to let through), every variable line pure, its value compiled as its condition would be and nothing
    -- registered (the pure read path's 0 B: scripts_size_spec); returns the first three picks and the number of
    -- variable lines.
    local function run(packs, name, C, o)
        local headless = require("Game.harness.headless")
        local c = C.character()
        c.form = o.form or c.form
        c.talents[16966] = o.shredding or c.talents[16966]
        for _, id in ipairs(o.known or {}) do
            c.known[#c.known + 1] = id
        end
        local H = headless.new({ character = c, pack = name })
        assert.are.same({}, H.loadErrors)
        H.ctl.level.target, H.ctl.distance.target = 60, 3
        H.ctl.unitIs.targettarget = o.tt
        H.Fire("PLAYER_TARGET_CHANGED")
        local lists = mp.parse(packs[name])
        H.Hekili.DB.profile.packs[name].lists = lists
        H.Hekili:LoadScripts()
        H.Hekili:ReviewPacks() -- the new lists and entries active
        local Sc = H.Hekili.Scripts
        local info, vars = Sc.PackInfo[name], 0
        local nerr = #H.errors
        for _, list in pairs(lists) do
            for _, e in ipairs(list) do
                if e.action == "variable" then
                    vars = vars + 1
                    assert.is_truthy(info.pure[e.var_name], e.var_name)
                    -- read as a value, it is the condition it replaced (EmulateSyntax's numeric mode adds no safebool)
                    local v = e.value:gsub("||", "|")
                    assert.are.equal(
                        Sc.SimToLua(Sc:EmulateSyntax(v)),
                        Sc.SimToLua(Sc:EmulateSyntax(v, true, nil, nil, true)),
                        e.var_name
                    )
                end
            end
        end
        for i = #H.errors, nerr + 1, -1 do -- the check above runs the values outside any pack: its reads are not the engine's
            H.errors[i] = nil
        end
        H.Fire("PLAYER_REGEN_DISABLED")
        local VS = H.ns.VirtualState
        local power, fixed = VS.Power, { est = 100, lo = 100, hi = 100, top = 100, conf = 1 }
        VS.Power = function(pt, now)
            return pt == 3 and fixed or power(pt, now)
        end
        assert.is_true(H.Hekili.Engine.Subscribe("Primary", function() end))
        assert(headless.cycle(H, H.ctl.now + 0.2))
        local picks = {}
        for j = 1, 3 do
            local r = H.Hekili.Engine.Output.Primary.recs[j]
            picks[j] = tostring(r and r.actionName)
        end
        assert.is_nil(next(H.Hekili.State.varDB)) -- pure: read in place, never registered
        for _, e in ipairs(H.errors) do -- every line's debug print and recheck generate, and nothing raises
            assert.is_truthy(o.allow and e:find(o.allow), e)
        end
        return picks, vars
    end

    local function has(picks, ...)
        for _, p in ipairs(picks) do
            for _, k in ipairs({ ... }) do
                if p == k then
                    return true
                end
            end
        end
        return false
    end

    -- Loaded in the engine as built, the hoisted target Feral pack's lines compile and its single-target builders fire
    -- (the re-pinned pack before CN25: its Shred and Claw lines did not load cleanly, and Faerie Fire was the only
    -- pick); Guardian's imported Cat lists likewise. With the idol auras, this kit lacks them: their reads raise.
    for _, idols in ipairs({ false, true }) do
        local title = "lets the built Feral and Guardian packs at the target recommend a builder"
        it(title .. (idols and ", the idol auras known" or ""), function()
            local dlw = require("Forever.helpers.druid_loop_world")
            local packs = built(idols)
            local allow = idols and "idol_" or nil
            local picks, vars = run(packs, "Feral (wowsims.com)", dlw.Feral, { allow = allow })
            assert.is_true(vars > 0)
            assert.is_true(has(picks, "shred", "claw"), table.concat(picks, " "))
            -- no Shredding Attacks and the target attacking us: Claw (wowsims's Claw line for that build)
            picks = run(packs, "Feral (wowsims.com)", dlw.Feral, { allow = allow, shredding = 0, tt = "player" })
            assert.is_true(has(picks, "claw"), table.concat(picks, " "))
            -- Guardian in Cat Form, its imported Cat lists reading the Feral variables from its own pack; the Bear
            -- content knows no Cat ability, so the character knows the Feral kit too (a level 60 Druid knows both)
            local cat = { allow = allow, form = 3, known = dlw.Feral.character().known }
            local catVars
            picks, catVars = run(packs, "Guardian (wowsims.com)", dlw.Guardian, cat)
            assert.are.equal(vars, catVars) -- every Feral variable line came with the import
            assert.is_true(has(picks, "shred", "claw"), table.concat(picks, " "))
        end)
    end
end)
