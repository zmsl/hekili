-- tests/Forever/core_guard_spec.lua (L2465, lane CORE-GUARD): a condition, or its recheck, that raises in play costs
-- its own line only. Through the real engine frame (Engine/Driver.lua's coroutine) at 60 frames a second, on headless
-- Arms with priorities of a few lines. `boom` raises while `flags.boom` says so: what the client does at x/0, which
-- no Lua here does by itself.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

local DT = 1 / 60
local DISPLAYS = { "Interrupts", "Defensives", "Cooldowns", "Primary", "AOE" }

local function body(vm)
    local H, S, Sc, Out, f, runs
    local flags = {}

    local function boot()
        H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        H.faultsExpected = true
        S, Sc, Out, f = H.Hekili.State, H.Hekili.Scripts, H.Hekili.Engine.Output, H.ns.EngineFrame
        flags.boom, flags.asked = nil, 0
        local kit = H.Hekili.Class.kit
        kit:RegisterStateExpr("boom", function()
            local on = flags.boom
            if type(on) == "function" then
                on = on()
            end
            if on then
                flags.asked = flags.asked + 1
                error("Division by zero")
            end
            return true
        end)
        H.Hekili:SpecializationChanged()
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        H.ctl.combat = true
        H.Fire("PLAYER_REGEN_DISABLED")
        H.ctl.power[1] = 60
        for _, d in ipairs(DISPLAYS) do
            H.ns.Output.Subscribe(d, function() end)
        end
        local update = H.Hekili.Update
        runs = 0
        H.Hekili.Update = function(...)
            runs = runs + 1
            return update(...)
        end
    end

    -- `lists`: list name -> SimC text; loaded as an import and an options edit do
    local function install(lists)
        local out = { precombat = {}, default = {} }
        for name, text in pairs(lists) do
            local lines, warnings = H.Hekili:ParseActionList(text, true)
            assert.are.same({}, warnings or {})
            for _, l in ipairs(lines) do
                l.enabled = true
            end
            out[name] = lines
        end
        flags.boom = nil -- the load runs each condition once: one that raises there is an Error for good
        H.Hekili.DB.profile.packs[ww.PACK].lists = out
        H.Hekili:LoadScripts()
        H.Hekili:ReviewPacks()
    end
    local function script(list, n)
        return Sc.DB[ww.PACK .. ":" .. list .. ":" .. n]
    end

    -- `seconds` of the fight: updates run, how many published Primary, and its first icon after each
    local function fight(seconds)
        local r0, v0, icons = runs, Out.Primary.version, {}
        local v = v0
        for i = 1, seconds * 60 do
            H.ctl.now = H.ctl.now + DT
            H.ctl.power[1] = 60
            H.RunTimers(H.ctl.now)
            if i % 3 == 0 then
                H.Hekili:ForceUpdate("TEST")
            end
            f.__scripts.OnUpdate(f, DT)
            if Out.Primary.version > v then
                v = Out.Primary.version
                local r = Out.Primary.recs[1]
                icons[#icons + 1] = r and r.actionName or "none"
            end
        end
        return runs - r0, v - v0, icons
    end
    -- every update of `seconds` published, and the first icon was `action` in all of them
    local function shows(action, seconds)
        local n, published, icons = fight(seconds or 2)
        assert.is_true(n > 5, "updates ran: " .. n)
        assert.are.equal(n, published)
        for _, icon in ipairs(icons) do
            assert.are.equal(action, icon)
        end
    end
    local function logged(text)
        local n, records = 0, 0
        for _, k in ipairs(H.Hekili.ErrorKeys) do
            if k:find(text, 1, true) then
                n, records = n + H.Hekili.ErrorDB[k].n, records + 1
            end
        end
        return n, records
    end
    -- `bad` guarded on both sides: the line is offered before, not while it raises, and again after
    local function faults(lists, before, during)
        install(lists)
        shows(before)
        flags.boom = true
        shows(during)
        assert.is_true(flags.asked > 0)
        assert.is_true(Sc.Faults > 0)
        flags.boom = nil
        shows(before)
    end

    describe("a condition that raises", function()
        lazy_setup(boot)
        before_each(function()
            flags.boom, flags.asked = nil, 0
        end)

        it("for 5 s of a fight stops no update, and its line is back after them" .. vm, function()
            install({ default = "actions+=/rend,if=boom\nactions+=/sunder_armor" })
            H.Fire("PLAYER_REGEN_ENABLED")
            H.Fire("PLAYER_REGEN_DISABLED")
            flags.boom = function()
                local t = S.time
                return t > 20 and t < 25
            end
            shows("rend", 18)
            local n, published, icons = fight(12)
            assert.are.equal(n, published)
            local seen = {}
            for _, icon in ipairs(icons) do
                seen[icon] = (seen[icon] or 0) + 1
            end
            assert.is_true(seen.rend > 15 and seen.sunder_armor > 15, "rend " .. tostring(seen.rend))
            assert.are.equal(n, seen.rend + seen.sunder_armor)
        end)

        it("on an action line skips that line" .. vm, function()
            faults({ default = "actions+=/rend,if=boom\nactions+=/sunder_armor" }, "rend", "sunder_armor")
        end)

        it("comparing a number with nothing" .. vm, function()
            install({ default = "actions+=/rend,if=rage>30\nactions+=/sunder_armor" })
            shows("rend")
            local s = script("default", 1)
            s.Conditions = setfenv(assert(loadstring("return rage.current > no_such_table.x")), S)
            shows("sunder_armor")
        end)

        it("on a call_action_list line skips its list" .. vm, function()
            faults({
                default = "actions+=/call_action_list,name=one,if=boom\nactions+=/sunder_armor",
                one = "actions+=/rend",
            }, "rend", "sunder_armor")
        end)

        it("inside a called list skips that line" .. vm, function()
            faults({
                default = "actions+=/call_action_list,name=one\nactions+=/sunder_armor",
                one = "actions+=/rend,if=boom\nactions+=/hamstring",
            }, "rend", "hamstring")
        end)

        it("on a run_action_list line lets the lines below it go on" .. vm, function()
            faults({
                default = "actions+=/run_action_list,name=one,if=boom\nactions+=/sunder_armor",
                one = "actions+=/rend",
            }, "rend", "sunder_armor")
        end)

        it("on a plain pool line stops holding the lines below it" .. vm, function()
            faults({ default = "actions+=/pool_resource,if=boom\nactions+=/sunder_armor" }, "none", "sunder_armor")
        end)

        it("on a variable takes its value_else" .. vm, function()
            for _, op in ipairs({ "set", "setif" }) do
                faults({
                    default = "actions+=/variable,name=v,op="
                        .. op
                        .. ",value=1,value_else=2,if=boom\nactions+=/rend,if=variable.v=1\nactions+=/hamstring,if=variable.v=2",
                }, "rend", "hamstring")
            end
        end)

        it("in a pure variable's value skips the line that reads it" .. vm, function()
            faults({
                default = "actions+=/variable,name=p,pure=1,value=boom\nactions+=/rend,if=variable.p\nactions+=/sunder_armor",
            }, "rend", "sunder_armor")
        end)

        it("on an open_window or close_window line leaves the window as it is" .. vm, function()
            local w = "actions+=/window,name=w,duration=1000"
            install({
                windows = w,
                default = "actions+=/open_window,name=w,if=boom\nactions+=/rend,if=window.w.up\nactions+=/sunder_armor",
            })
            flags.boom = true
            shows("sunder_armor")
            assert.is_true(flags.asked > 0)
            install({
                windows = w,
                default = "actions+=/close_window,name=w,if=boom\nactions+=/open_window,name=w,if=!window.w.up\n"
                    .. "actions+=/rend,if=window.w.up\nactions+=/sunder_armor",
            })
            flags.boom, flags.asked = true, 0
            shows("rend")
            assert.is_true(flags.asked > 0)
        end)

        it("on a sequence line shows none of its steps" .. vm, function()
            faults(
                { default = "actions+=/sequence,name=q,if=boom:rend:hamstring\nactions+=/sunder_armor" },
                "rend",
                "sunder_armor"
            )
            install({ default = "actions+=/strict_sequence,name=q:rend,if=boom:hamstring\nactions+=/sunder_armor" })
            flags.boom = true
            shows("sunder_armor")
        end)
    end)

    describe("a recheck that raises", function()
        lazy_setup(boot)
        before_each(function()
            flags.boom, flags.asked = nil, 0
        end)

        it("gives no times; its condition still counts (a resource beside a yes or no)" .. vm, function()
            install({ default = "actions+=/rend,if=rage=buff.battle_shout.down\nactions+=/sunder_armor" })
            assert.is_nil(script("default", 1).Error)
            shows("sunder_armor")
            assert.is_true(Sc.Faults > 0)
        end)

        it("joined with the variables' falls back to its parts for good" .. vm, function()
            install({
                default = "actions+=/variable,name=a,value=rage,if=rage>1\n"
                    .. "actions+=/variable,name=b,value=time,if=time>1\n"
                    .. "actions+=/rend,if=rage>200&variable.a>200&variable.b>1e6\nactions+=/sunder_armor",
            })
            shows("sunder_armor")
            local s = script("default", 3)
            assert.is_function(s.JoinedRecheck)
            local ids = {}
            for id in pairs(s.AllRechecks) do
                ids[#ids + 1] = id
            end
            assert.is_true(#ids >= 2)
            table.sort(ids)
            s.JoinedRecheck = function()
                error("joined")
            end
            s.AllRechecks[ids[1]] = function()
                error("one part")
            end
            local asked = 0
            s.AllRechecks[ids[2]] = function()
                asked = asked + 1
                return 1.25
            end
            shows("sunder_armor")
            assert.is_false(s.JoinedRecheck)
            assert.is_true(asked > 0)
            assert.are.same({ 1, 1 }, { select(2, logged("one part")), 1 })
            assert.are.equal(0, (logged("joined")))
        end)

        it("of a line that holds the ones below it holds as if it had no end" .. vm, function()
            install({ default = "actions+=/pool_resource,if=rage>30\nactions+=/sunder_armor" })
            assert.is_function(script("default", 1).Recheck)
            for _, bad in ipairs({
                function()
                    error("tune")
                end,
                function()
                    return false, nil, "x"
                end,
            }) do
                script("default", 1).Recheck = bad
                shows("none")
            end
        end)
    end)
end

-- once per VM: make test's LuaJIT pass runs the first, its PUC pass (`--tags=puc`) the second
describe("a fault in play", function()
    body("")
end)
describe("a fault in play", function()
    body(" #puc")
end)
