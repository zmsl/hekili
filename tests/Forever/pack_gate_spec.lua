-- tests/Forever/pack_gate_spec.lua: a record-only arm's own floors (pack_gate.ARM_FLOORS, L1795).
local ab = require("Game.harness.ab")
local pack_gate = require("Forever.helpers.pack_gate")

describe("pack_gate's arm floors", function()
    it("replace the named fields in that arm alone; every other field and arm keeps M.FLICKER's", function()
        local arm, check, own = ab.arm, ab.check, pack_gate.ARM_FLOORS.bands["Arms"]
        finally(function()
            ab.arm, ab.check, pack_gate.ARM_FLOORS.bands["Arms"] = arm, check, own
        end)
        -- the bands Arms row names no flicker since ARMS-111 (L2300): a stand-in row, as its old 0.31
        pack_gate.ARM_FLOORS.bands["Arms"] = { flicker = 0.31 }
        local missed
        ab.check = function(ok, _, line)
            if not ok then
                missed[#missed + 1] = line:match("^[^:]+")
            end
        end
        local fl = pack_gate.FLICKER["Arms"]
        local r = { flicker = 0.30, retracted = 0, readyShort = 0, heldReady = fl.heldReady + 1, loOver = 0 }
        for name, want in pairs({
            default = { "flicker floor", "held-while-ready floor" },
            bands = { "held-while-ready floor" },
            ["bands-drop"] = { "flicker floor", "held-while-ready floor" },
        }) do
            ab.arm = function()
                return name
            end
            missed = {}
            pack_gate.flicker("Arms", r, "line", true)
            assert.are.same(want, missed, name)
        end
    end)

    -- (L1814) the gated shipped arm: a row it measured reads ok there, the default and bands arms keep their floors
    it("the shipped arm's own floors apply in that arm alone, each only where it reads worse", function()
        local arm, check = ab.arm, ab.check
        finally(function()
            ab.arm, ab.check = arm, check
        end)
        local missed
        ab.check = function(ok, _, line)
            if not ok then
                missed[#missed + 1] = line:match("^[^:]+")
            end
        end
        -- Fury 2H L60's flicker: M.FLICKER 0.05 (bands has no row of its own), shipped 0.11 (FLOORS-130)
        local r = { flicker = 0.06, retracted = 0, readyShort = 0, heldReady = 0, loOver = 0 }
        for name, want in pairs({
            default = { "flicker floor" },
            bands = { "flicker floor" },
            shipped = {},
        }) do
            ab.arm = function()
                return name
            end
            missed = {}
            pack_gate.flicker("Fury 2H L60", r, "line", true)
            assert.are.same(want, missed, name)
        end
        local fields =
            { flicker = true, retracted = true, readyShort = true, heldReady = true, loOver = true, agreement = true }
        for label, own in pairs(pack_gate.ARM_FLOORS.shipped) do
            local fl = pack_gate.FLICKER[label]
            assert.is_table(fl, label) -- a gated label's other fields come from M.FLICKER
            for k, v in pairs(own) do
                if k ~= "cause" then -- a row's causes, not a floor (the cause spec below)
                    assert.is_true(fields[k], label .. " " .. k)
                    -- named only where the shipped arm reads otherwise: worse, or (lane R14 review m4) better than a
                    -- default floor raised by a default-arm cause (Feral 0.13), at its own reading + 0.01
                    assert.is_true(v ~= (fl[k] or 0), label .. " " .. k)
                end
            end
        end
    end)

    -- (L2488) an arm row's `agreement` is that arm's bar; the live arm alone writes it as a row of its own, a reported
    -- label's too (Guardian: M.gate, which judges it elsewhere, never runs there)
    it("hold an arm's own agreement bar, and the live arm's agreement row", function()
        local arm, check, floors = ab.arm, ab.check, pack_gate.ARM_FLOORS.live
        finally(function()
            ab.arm, ab.check, pack_gate.ARM_FLOORS.live = arm, check, floors
        end)
        pack_gate.ARM_FLOORS.live = { Guardian = { agreement = 0.95 }, Arms = { agreement = 0.5 } }
        local rows
        ab.check = function(ok, _, line)
            rows[#rows + 1] = (ok and "ok " or "MISS ") .. line
        end
        local r = { agreement = 0.9, flicker = 0, retracted = 0, readyShort = 0, heldReady = 0, loOver = 0 }
        local function agreement(name, label)
            ab.arm = function()
                return name
            end
            rows = {}
            pack_gate.flicker(label, r, "L", true)
            return table.concat(rows, "\n"):match("(%S+ agreement floor: L)")
        end
        assert.are.equal("MISS agreement floor: L", agreement("live", "Guardian")) -- its own 0.95
        assert.are.equal("ok agreement floor: L", agreement("live", "Fury 2H L60")) -- the plain 0.85
        for _, name in ipairs({ "default", "shipped", "bands" }) do
            assert.is_nil(agreement(name, "Guardian"), name)
        end
        local m = { errors = 0, raises = 0, selfCheck = 0, misses = {}, secrets = {} }
        local g = { agreement = 0.6, reactMedian = 0, reactP90 = 0, per100 = {}, per100U = {}, cpuRatio = 0 }
        for name, want in pairs({ live = "ok L", default = "MISS L" }) do -- M.gate judges by the same bar
            ab.arm = function()
                return name
            end
            rows = {}
            pack_gate.gate(m, g, "L", "Arms")
            assert.are.equal(want, rows[1], name)
        end
    end)

    it("merge the arm's loOver too: a row its default floors would MISS reads ok", function()
        local arm, check, own = ab.arm, ab.check, pack_gate.ARM_FLOORS.bands["SM Ruin"]
        finally(function()
            ab.arm, ab.check, pack_gate.ARM_FLOORS.bands["SM Ruin"] = arm, check, own
        end)
        -- no arm names a loOver floor since band-edge (L1947): a stand-in row, as the old bands SM Ruin 279
        pack_gate.ARM_FLOORS.bands["SM Ruin"] = { loOver = 279 }
        local missed
        ab.check = function(ok, _, line)
            if not ok then
                missed[#missed + 1] = line:match("^%S+")
            end
        end
        local r = { flicker = 0, retracted = 0, readyShort = 0, heldReady = 0, loOver = 279 }
        for name, want in pairs({ default = { "floor-above-truth" }, bands = {} }) do
            ab.arm = function()
                return name
            end
            missed = {}
            pack_gate.flicker("SM Ruin", r, "line", true)
            assert.are.same(want, missed, name)
        end
    end)

    it("the live tag, all the live arm's gate-body runs, is on the six 20-fight specs hit amounts reach", function()
        local ls = assert(io.popen("grep -rl '^describe(.*#live' tests"))
        local got = {}
        for path in ls:lines() do
            got[#got + 1] = path:match("([^/]+)_spec%.lua$")
        end
        ls:close()
        table.sort(got)
        assert.are.same({
            "loop_druid_guardian",
            "loop_warrior",
            "loop_warrior_fury",
            "loop_warrior_fury24",
            "loop_warrior_fury2h",
            "loop_warrior_protection",
        }, got)
    end)
end)

describe("wowsims.ready, the replay's ready-time gate", function()
    -- (L2499) the timing fixture is the default arm's: any other arm, a gated one too, only records its distance from it
    it("asserts the fixture in the default arm and records it in the gated one", function()
        local timing, ws = require("Game.harness.timing"), require("Forever.helpers.wowsims")
        local arm, check, record, rows, save = ab.arm, ab.check, ab.record, timing.rows, timing.write
        finally(function()
            ab.arm, ab.check, ab.record, timing.rows, timing.write = arm, check, record, rows, save
        end)
        ab.check = assert -- as a gated arm judges, no .ab row written
        timing.write = function() end -- TIMING=record must not save the planted row
        local moved, wrote
        timing.rows = function()
            local r = dofile(ws.FIXTURES .. "timing_warrior_protection.lua")
            if moved then
                r[8][5] = 9.9
            end
            return r
        end
        ab.record = function(label, line, ok)
            wrote[#wrote + 1] = { label, ok, line:match("^%d+ of") }
        end
        local function ready(name, m)
            ab.arm = function()
                return name
            end
            moved, wrote = m, {}
            return pcall(ws.ready, "P", "warrior_protection", { timing = { flips = {} } })
        end
        assert.is_true(ready("default", false))
        local ok, err = ready("default", true)
        assert.is_false(ok)
        assert.is_truthy(tostring(err):find("decision 8", 1, true), tostring(err))
        for m, want in pairs({ [false] = "0 of", [true] = "1 of" }) do
            assert.is_true(ready("shipped", m))
            assert.are.same({ { "P timing", not m, want } }, wrote)
        end
    end)
end)

-- (refactor lane 4, L1827) every floor names its cause: pack_gate.lua's header, "The cause field"
local function token(s)
    return s:match("^L%d+$") or s:match("^%w[%w%./_-]*@%x%x%x%x%x%x%x+$")
end

local function causeOk(c)
    if c == "untraced" then
        return true
    end
    if type(c) ~= "string" then
        return false
    end
    for part in (c .. " + "):gmatch("(.-) %+ ") do
        if not token(part) then
            return false
        end
    end
    return true
end

--- Every problem with the causes of `tables` ({ name = { label = row } }), sorted: a floor field above 0 with no
--- cause or a malformed one, or a cause naming no floor of its row.
local function causeProblems(tables)
    local out = {}
    for name, rows in pairs(tables) do
        for label, row in pairs(rows) do
            local cause = row.cause or {}
            for k, v in pairs(row) do
                if k ~= "cause" and v ~= 0 and not causeOk(cause[k]) then
                    out[#out + 1] = ("%s %s %s: cause %s"):format(name, label, k, tostring(cause[k]))
                end
            end
            for k in pairs(cause) do
                if (row[k] or 0) == 0 then
                    out[#out + 1] = ("%s %s %s: a cause with no floor"):format(name, label, k)
                end
            end
        end
    end
    table.sort(out)
    return out
end

describe("pack_gate's floor causes", function()
    it("every floor field above 0 in M.FLICKER and both ARM_FLOORS tables names its cause #self", function()
        local tables = { FLICKER = pack_gate.FLICKER }
        for arm, rows in pairs(pack_gate.ARM_FLOORS) do
            tables[arm] = rows
        end
        assert.are.same({}, causeProblems(tables))
    end)

    it("the check refuses a missing, malformed or stray cause and takes the three forms #self", function()
        assert.are.same(
            {
                "t A flicker: cause nil",
                "t B flicker: cause because",
                "t C flicker: cause untraced + L1",
                "t D heldReady: a cause with no floor",
                "t E loOver: cause L12 + abc@12",
            },
            causeProblems({
                t = {
                    A = { flicker = 0.1 },
                    B = { flicker = 0.1, cause = { flicker = "because" } },
                    C = { flicker = 0.1, cause = { flicker = "untraced + L1" } },
                    D = { flicker = 0, heldReady = 0, cause = { heldReady = "L1" } },
                    E = { loOver = 3, cause = { loOver = "L12 + abc@12" } },
                    F = {
                        flicker = 0.1,
                        loOver = 2,
                        heldReady = 1,
                        retracted = 0,
                        cause = {
                            flicker = "L1814",
                            loOver = "untraced",
                            heldReady = "integ/0.10.1@5bd9a14d5 + L1383",
                        },
                    },
                },
            })
        )
    end)

    -- item 4 (L1889 7): the one rule names an arm row in both arm tables or lists why not (M.ONE_RULE_EXCEPTIONS)
    it("the bands and shipped tables name the same fields, but for the listed exceptions #self", function()
        local B, S = pack_gate.ARM_FLOORS.bands, pack_gate.ARM_FLOORS.shipped
        local only = {}
        for _, pair in ipairs({ { "bands", B, S }, { "shipped", S, B } }) do
            for label, row in pairs(pair[2]) do
                for k in pairs(row) do
                    if k ~= "cause" and (pair[3][label] or {})[k] == nil then
                        only[#only + 1] = pair[1] .. " " .. label .. " " .. k
                    end
                end
            end
        end
        table.sort(only)
        local listed = {}
        for _, e in ipairs(pack_gate.ONE_RULE_EXCEPTIONS) do
            assert.is_string(e.why, e[2])
            local rows = e[1] == "FLICKER" and pack_gate.FLICKER or pack_gate.ARM_FLOORS[e[1]]
            if not e[2] then -- a whole arm: each of its rows names every field
                for label, row in pairs(rows) do
                    for _, k in ipairs({ "agreement", "flicker", "retracted", "readyShort", "heldReady", "loOver" }) do
                        assert.is_number(row[k], e[1] .. " " .. label .. " " .. k)
                    end
                end
            else
                assert.is_number((rows[e[2]] or {})[e[3]], table.concat(e, " ")) -- a listed row exists
            end
            if e[2] and e[1] ~= "FLICKER" then
                listed[#listed + 1] = table.concat(e, " ")
            end
        end
        table.sort(listed)
        assert.are.same(listed, only)
        -- the FLICKER rows whose reading equals the floor (gate-ab default arm, 672c0df31): the rule's + 0.01 would loosen them
        for _, at in ipairs({ { "Fury L60", "retracted" } }) do
            local found
            for _, e in ipairs(pack_gate.ONE_RULE_EXCEPTIONS) do
                found = found or (e[1] == "FLICKER" and e[2] == at[1] and e[3] == at[2])
            end
            assert.is_true(found, "FLICKER " .. at[1] .. " " .. at[2] .. " reads its floor: list it")
        end
        for label, row in pairs(B) do -- the bands arm, as the shipped one: named only where it reads worse
            local fl = pack_gate.FLICKER[label]
            assert.is_table(fl, label)
            for k, v in pairs(row) do
                assert.is_true(k == "cause" or v > (fl[k] or 0), label .. " " .. k)
            end
        end
    end)
end)

--- Every ["key"] that repeats inside one table literal of `src` (Lua keeps the last one, so the first row would vanish
--- with no error: WT-1 review H1), as "line: key (first at line)". A table opens at a line ending in "{" and closes at
--- the next line at its indent that starts with "}"; a key line's table is the innermost one open.
local function duplicateKeys(src)
    local out, open, n = {}, {}, 0
    for line in (src .. "\n"):gmatch("(.-)\n") do
        n = n + 1
        local ind = #line:match("^%s*")
        local top = open[#open]
        if top and top.ind == ind and line:match("^%s*}") then
            open[#open] = nil
        end
        top = open[#open]
        local key = line:match('^%s*%["([^"]+)"%]%s*=')
        if key and top then
            if top.keys[key] then
                out[#out + 1] = ("%d: %s (first at %d)"):format(n, key, top.keys[key])
            end
            top.keys[key] = top.keys[key] or n
        end
        if line:gsub("%-%-.*$", ""):match("{%s*$") then
            open[#open + 1] = { ind = ind, keys = {} }
        end
    end
    return out
end

describe("pack_gate's floor tables", function()
    it("repeat no row key inside one table literal (a repeat hides the first row) #self", function()
        assert.are.same(
            { "9: Fury L24 (first at 8)" },
            duplicateKeys(table.concat({
                "M.T = {",
                "    shipped = {",
                '        ["Fury L24"] = { flicker = 0.28 },',
                '        ["Arms"] = { flicker = 0.1 },',
                "    },",
                '    ["Fury L24"] = { flicker = 0.1 }, -- another table: no repeat',
                "    bands = {",
                '        ["Fury L24"] = { flicker = 0.2 },',
                '        ["Fury L24"] = { flicker = 0.22 },',
                "    },",
                "}",
            }, "\n"))
        )
        local fh = assert(io.open("tests/Forever/helpers/pack_gate.lua"))
        local src = fh:read("*a")
        fh:close()
        assert.are.same({}, duplicateKeys(src))
    end)

    -- L2123: a row with two failing floor fields raises once and names both (default arm)
    local function names(fn, ...)
        local ok, err = pcall(fn, ...)
        assert.is_false(ok)
        return err
    end

    it("M.flicker reports every failing field of the row", function()
        local fl = pack_gate.FLICKER["Arms"]
        local r = {
            flicker = fl.flicker + 1,
            retracted = 0,
            readyShort = (fl.readyShort or 0) + 1,
            heldReady = 0,
            loOver = 0,
        }
        local err = names(pack_gate.flicker, "Arms", r, "L", true)
        assert.is_truthy(err:find("flicker floor", 1, true))
        assert.is_truthy(err:find("ready-while-short floor", 1, true))
    end)

    it("M.gate reports every failing field of the row", function()
        local m = { errors = 0, raises = 0, selfCheck = 0, misses = {}, secrets = {} }
        local r = { agreement = 0, reactMedian = 5, reactP90 = 0, per100 = {}, per100U = {}, cpuRatio = 0 }
        local err = names(pack_gate.gate, m, r, "L", "x")
        assert.are.equal(2, select(2, err:gsub("x: L", "")))
    end)

    it("fury_gate.solo reports every failing bar", function()
        local fury = require("Forever.helpers.fury_gate")
        local solo = pack_gate.solo
        finally(function()
            pack_gate.solo = solo
        end)
        pack_gate.solo = function()
            return {
                agreement = 0,
                reactP90 = 99,
                per100U = {},
                dps = 1,
                never = 0,
                idleA = 0,
                idleB = 0,
                upA = {},
                upB = {},
                focus = 1,
                pressedBy = {},
            },
                "L"
        end
        local err = names(fury.solo, 20, { agreement = 1, reactP90 = 1, unmatched = 0, dps = 1, overpower = 0 })
        assert.is_truthy(err:find("Fury L20: L\nFury L20: L", 1, true))
    end)
end)
