-- tests/Forever/wowsims_siml_spec.lua (CN2 export side, translator-1.md): export.lua M.request reads a recipe's `apl`,
-- `gear`, `player.gear` and `build` path that ends in `.siml` through the CLI's `siml parse -json` (M.simlParse, which
-- drift.lua shares), and only with the CLI of a checkout at the spec's pin. Data: wowsims/forever (MIT).
local ex = assert(loadfile("tools/wowsims/export.lua"))()
local json = require("dkjson")

local function slurp(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local function spit(path, s)
    local f = assert(io.open(path, "wb"))
    f:write(s)
    f:close()
end

-- the checkout at the pin and its oracle CLI (docs/dev/wowsims-packs.md "The pin"); absent off this machine
local PIN_ROOT = (os.getenv("HOME") or "") .. "/src/wowsims-pin-a4bb3482df"
local PIN_CLI = PIN_ROOT .. "/wowsimcli-sim-pin"
local function present(path)
    local f = io.open(path, "rb")
    return f ~= nil and f:close()
end

describe("export.lua .siml recipe paths", function()
    it("refuses a .siml path unless the CLI is the checkout's at the spec's pin, naming spec, pin and path", function()
        local dir = os.tmpname()
        os.remove(dir)
        os.execute("mkdir -p '" .. dir .. "'")
        local cli = dir .. "/wowsimcli-sim-pin" -- a non-git directory: at no pin
        spit(cli, '#!/bin/sh\necho \'{"type":"TypeAPL"}\'\n')
        os.execute("chmod +x '" .. cli .. "'")
        spit(dir .. "/gear.json", '{"items":[]}')
        local r = { name = "S", apl = "a/default.apl.siml", player = { gear = "gear.json", specKey = "rogue" } }
        local ok, err = pcall(ex.request, r, dir, "paladin_retribution", cli)
        os.execute("rm -rf '" .. dir .. "'")
        assert.is_false(ok)
        err = tostring(err)
        assert.is_truthy(err:find("paladin_retribution", 1, true), err)
        assert.is_truthy(err:find(ex.pin("paladin_retribution"), 1, true), err)
        assert.is_truthy(err:find("a/default.apl.siml", 1, true), err)
        assert.is_truthy(err:find(cli, 1, true), err) -- the CLI and its head (none here)
        assert.is_truthy(err:find("no commit", 1, true), err)
    end)

    it("refuses a spec at the pin with a CLI whose checkout is at another commit, naming that head", function()
        local dir = os.tmpname()
        os.remove(dir)
        os.execute("mkdir -p '" .. dir .. "'")
        os.execute(
            "cd '" .. dir .. "' && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m old"
        )
        local pipe = assert(io.popen("git -C '" .. dir .. "' rev-parse HEAD"))
        local head = pipe:read("*l")
        pipe:close()
        local cli = dir .. "/wowsimcli-sim-pin"
        spit(dir .. "/gear.json", '{"items":[]}')
        local spec = "paladin_protection"
        local r = { name = "S", apl = "a/default.apl.siml", player = { gear = "gear.json", specKey = "rogue" } }
        local ok, err = pcall(ex.request, r, dir, spec, cli)
        os.execute("rm -rf '" .. dir .. "'")
        assert.is_false(ok)
        err = tostring(err)
        for _, want in ipairs({ spec, ex.pin(spec), "a/default.apl.siml", cli, head }) do
            assert.is_truthy(err:find(want, 1, true), want .. " in " .. err)
        end
    end)

    it("quotes a CLI and a .siml path holding a quote for the shell", function()
        local base = os.tmpname()
        os.remove(base)
        local dir = base .. "it's"
        os.execute('mkdir -p "' .. dir .. '"')
        local cli = dir .. "/cli"
        spit(cli, '#!/bin/sh\ncat "$4.json"\n')
        os.execute('chmod +x "' .. cli .. '"')
        spit(dir .. "/a.apl.siml.json", '{"type":"TypeAPL"}')
        local ok, t = pcall(ex.simlParse, cli, dir .. "/a.apl.siml", "test")
        os.execute('rm -rf "' .. dir .. '"')
        assert(ok, t)
        assert.are.equal("TypeAPL", t.type)
    end)

    it("keeps a recipe player's inFrontOfTarget in the request", function()
        local gear = os.tmpname()
        spit(gear, '{"items":[]}')
        local p = ex.request(
            { name = "F", player = { gear = gear, specKey = "protectionPaladin", inFrontOfTarget = true } },
            "",
            "paladin_protection"
        ).raid.parties[1].players[1]
        os.remove(gear)
        assert.is_true(p.inFrontOfTarget)
    end)

    it("gives drift's new side a .siml build over its defaults, as M.request does (one implementation)", function()
        local drift = assert(loadfile("tools/wowsims/drift.lua"))()
        local dir = os.tmpname()
        os.remove(dir)
        os.execute("mkdir -p '" .. dir .. "'")
        local cli = dir .. "/cli" -- a fake CLI: the JSON beside each .siml
        spit(cli, '#!/bin/sh\ncat "$4.json"\n')
        os.execute("chmod +x '" .. cli .. "'")
        spit(dir .. "/b.siml", "") -- drift checks the file is in the tree
        spit(dir .. "/d.siml", "")
        spit(dir .. "/b.siml.json", '{"player":{"class":"ClassHunter","equipment":{"items":[{"id":9}]}}}')
        spit(dir .. "/d.siml.json", '{"player":{"race":"RaceOrc","buffs":{"giftOfTheWild":2}}}')
        local ok, req = pcall(
            drift.newRequest,
            ex,
            { name = "B", build = "b.siml", defaults = "d.siml" },
            "hunter_survival",
            dir,
            cli,
            {}
        )
        os.execute("rm -rf '" .. dir .. "'")
        assert(ok, req)
        local p = req.raid.parties[1].players[1]
        assert.are.same({ "RaceOrc", 2, 9 }, { p.race, p.buffs and p.buffs.giftOfTheWild, p.equipment.items[1].id })
    end)

    it("still reads a .json path as JSON, with no CLI", function()
        local gear = os.tmpname()
        spit(gear, '{"items":[{"id":3}]}')
        local p = ex.request({ name = "J", player = { gear = gear, specKey = "rogue" } }, "", "paladin_retribution")
        os.remove(gear)
        assert.are.equal(3, p.raid.parties[1].players[1].equipment.items[1].id)
    end)

    local real = present(PIN_CLI) and it or pending
    -- the checkout at that spec's own pin (PAL moved it to 09ff1b358c; its default.apl.siml is a4bb's byte for byte)
    local RET_ROOT = (os.getenv("HOME") or "") .. "/src/wowsims-pin-" .. ex.pin("paladin_retribution"):sub(1, 10)
    local RET_CLI = RET_ROOT .. "/wowsimcli-sim-pin"
    local retReal = present(RET_CLI) and it or pending
    retReal(
        "parses the pin's Retribution .apl.siml and .gear.siml (a scratch recipe) as the translator's fixture",
        function()
            local spec = "paladin_retribution"
            -- a scratch player table over the APL file (the recipe itself reads builds/unsealed_wrath.siml)
            local r = ex.recipe(spec)
            r.siml = nil
            r.apl = "ui/specs/paladin/retribution/apls/default.apl.siml"
            r.player = {
                race = "RaceHuman",
                class = "ClassPaladin",
                gear = "ui/specs/paladin/retribution/gear_sets/default.gear.siml",
                talentsString = "050250002-501-05233011201301351",
                specKey = "retributionPaladin",
                options = { classOptions = setmetatable({}, { __jsontype = "object" }) },
            }
            local ok, req = pcall(ex.request, r, RET_ROOT, spec, RET_CLI)
            assert(ok, req)
            local p = req.raid.parties[1].players[1]
            local want = json.decode(slurp("tests/Forever/fixtures/wowsims_siml_" .. spec .. "_a4bb.apl.json"))
            assert.are.same(want, p.rotation)
            assert.is_true(#p.equipment.items > 0)
        end
    )

    -- the checkout at that spec's own pin (HUN H1 moved it to 09ff1b358c; ~/src/wowsims-pin-<first 10 of the pin>)
    local SV_ROOT = (os.getenv("HOME") or "") .. "/src/wowsims-pin-" .. ex.pin("hunter_survival"):sub(1, 10)
    local SV_CLI = SV_ROOT .. "/wowsimcli-sim-pin"
    local svReal = present(SV_CLI) and it or pending
    svReal("parses a whole .siml build over its defaults, with a .siml gear set (the Hunters' shape)", function()
        local ok, req = pcall(ex.request, {
            name = "S",
            build = "ui/specs/hunter/dps/builds/sv_weave.siml",
            defaults = "ui/specs/hunter/dps/defaults.siml",
            gear = "ui/specs/hunter/dps/gear_sets/prebis_weave.gear.siml",
        }, SV_ROOT, "hunter_survival", SV_CLI)
        assert(ok, req)
        local p = req.raid.parties[1].players[1]
        assert.are.same({ "RaceOrc", "TypeAPL" }, { p.race, p.rotation.type }) -- the race is the defaults'
        assert.is_true(#p.equipment.items > 0)
    end)
end)
