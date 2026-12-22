-- tests/Forever/core_guard_spec.lua (L2465, lane CORE-GUARD): a condition, or its recheck, that raises in play costs
-- its own line only. Through the real engine frame (Engine/Driver.lua's coroutine) at 60 frames a second, on headless
-- Arms with priorities of a few lines. `boom` raises while `flags.boom` says so: what the client does at x/0, which
-- no Lua here does by itself.
local headless = require("Game.harness.headless")
local G = require("Forever.helpers.apl_golden")
local ww = require("Forever.helpers.warrior_world")

local error, type = error, type -- `boom` runs in the engine's own environment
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
        H.Hekili.Print = function(_, msg)
            H.prints[#H.prints + 1] = msg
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
        flags.boom = nil
        H.Hekili.DB.profile.packs[ww.PACK].lists = out
        H.Hekili:LoadScripts()
        H.Hekili:ReviewPacks()
    end
    local function script(list, n)
        return Sc.DB[ww.PACK .. ":" .. list .. ":" .. n]
    end

    local function channeled(lists)
        H.Hekili.Class.abilities.hamstring.channeled = true
        install(lists)
        H.Hekili.Class.abilities.hamstring.channeled = nil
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

    describe("the guard", function()
        lazy_setup(boot)
        before_each(function()
            flags.boom, flags.asked = nil, 0
        end)

        it("puts back what a read had moved when it raised" .. vm, function()
            install({ default = "actions+=/rend,if=boom\nactions+=/sunder_armor" })
            shows("rend")
            local s = script("default", 1)
            local was
            local function now()
                was = { S.this_action, S.scriptID, S.delay, S.offset }
            end
            now()
            local function moves()
                S.this_action, S.scriptID, S.delay, S.offset = "slam", "x:default:9", 7, 3
                return true
            end
            flags.boom = moves
            assert.is_false((Sc:CheckScript(s.ID)))
            assert.are.same(was, { S.this_action, S.scriptID, S.delay, S.offset })
            assert.is_false((Sc:CheckScript(s.ID, "rend")))
            assert.are.same(was, { S.this_action, S.scriptID, S.delay, S.offset })
            local function recheck()
                return S.boom
            end
            assert.are.equal(0, select("#", Sc:RecheckTimes(s, recheck)))
            assert.are.same(was, { S.this_action, S.scriptID, S.delay, S.offset })
            s.JoinedRecheck = recheck
            assert.are.equal(0, select("#", Sc:RecheckTimes(s, recheck)))
            assert.is_false(s.JoinedRecheck)
            assert.are.same(was, { S.this_action, S.scriptID, S.delay, S.offset })
            channeled({ default = "actions+=/hamstring,chain=boom" })
            now()
            flags.boom = moves
            assert.is_false((Sc.Channels[ww.PACK].hamstring.chain()))
            assert.are.same(was, { S.this_action, S.scriptID, S.delay, S.offset })
            install({ default = "actions+=/rend,if=boom&rage>1\nactions+=/sunder_armor" })
            s = script("default", 1)
            assert.is_function(s.Print)
            now()
            flags.boom = moves
            H.Hekili.ActiveDebug = true
            local ok, err = pcall(Sc.GetConditionsAndValues, Sc, s.ID)
            H.Hekili.ActiveDebug = false
            assert(ok, err)
            assert.are.same(was, { S.this_action, S.scriptID, S.delay, S.offset })
            flags.boom = nil
            assert.is_true(Sc:CheckScript(s.ID))
            assert.are.same({ 1, 2, nil, 4 }, {
                Sc:RecheckTimes(s, function()
                    return 1, 2, nil, 4
                end),
            })
        end)

        it("lets an aura whose own function raised answer again after it" .. vm, function()
            install({ default = "actions+=/rend,if=buff.battle_shout.remains=42\nactions+=/sunder_armor" })
            local aura, b = H.Hekili.Class.auras.battle_shout, S.buff.battle_shout
            aura.meta = {
                remains = function()
                    return S.boom and 42
                end,
            }
            rawset(b, "metastack", rawget(b, "metastack") or {})
            local s = script("default", 1)
            assert.is_true(Sc:CheckScript(s.ID))
            flags.boom = true
            assert.is_false((Sc:CheckScript(s.ID)))
            flags.boom = nil
            assert.is_true(Sc:CheckScript(s.ID))
            flags.boom = true
            Sc:RecheckTimes(s, function()
                return b.remains
            end)
            flags.boom = nil
            assert.are.equal(42, (Sc:RecheckTimes(s, function()
                return b.remains
            end)))
            aura.meta = nil
        end)

        it("covers a channel's options, line by line" .. vm, function()
            channeled({
                default = "actions+=/hamstring,interrupt_if=boom,chain=1\nactions+=/hamstring,interrupt_if=rage>50",
            })
            local c = Sc.Channels[ww.PACK].hamstring
            local rage = S.rage
            rage.actual, rage.actual_lo, rage.actual_hi, rage.fcount = 60, 60, 60, 0
            local n = Sc.Faults
            flags.boom = true
            assert.is_true(c.interrupt_if() and true) -- the other line's
            assert.are.equal(n + 1, Sc.Faults)
            rage.actual, rage.actual_lo, rage.actual_hi = 20, 20, 20
            assert.is_falsy(c.interrupt_if())
            assert.is_truthy(c.chain())
            channeled({ default = "actions+=/hamstring,chain=1\nactions+=/hamstring,chain=boom" })
            flags.boom = true
            assert.is_truthy(Sc.Channels[ww.PACK].hamstring.chain()) -- the line before it still counts
        end)

        -- CheckChannel for another ability while hamstring is channeled; it has no tick time, so only a break at once is true
        local function broken(lines, boom)
            channeled({ default = lines .. "\nactions+=/sunder_armor" })
            flags.boom = boom
            S.system.packName = ww.PACK
            local c = S.buff.casting
            local v1, v3, applied, expires = c.v1, c.v3, c.applied, c.expires
            c.v1, c.v3 = H.Hekili.Class.abilities.hamstring.id, 1
            c.applied, c.expires = S.query_time - 1, S.query_time + 5
            rawset(S, "channeling", true)
            local got = H.Hekili:CheckChannel("sunder_armor")
            rawset(S, "channeling", nil)
            c.v1, c.v3, c.applied, c.expires = v1, v3, applied, expires
            return got
        end
        it("never breaks a channel by an option that raises" .. vm, function()
            local line = "actions+=/hamstring,interrupt_global=1,interrupt="
            assert.is_true(broken(line .. "0"))
            assert.is_false(broken(line .. "boom"))
            assert.is_false(broken(line .. "boom", true))
            assert.is_false(broken(line .. "boom\nactions+=/hamstring,interrupt=0", true)) -- a line before this one's
        end)

        it("covers a snapshot: it is written, the raising entry's values with it" .. vm, function()
            install({ default = "actions+=/rend,if=boom&rage>1\nactions+=/sunder_armor" })
            flags.boom = true
            local text
            H.Hekili.ActiveDebug = true
            local ok, err = pcall(function()
                text = Sc:GetConditionsAndValues(script("default", 1).ID)
            end)
            H.Hekili.ActiveDebug = false
            assert(ok, err)
            assert.is_truthy(text:find("rage", 1, true))
        end)

        it("catches an entry made with the + button and typed half way" .. vm, function()
            install({
                default = "actions+=/call_action_list,name=one\nactions+=/sunder_armor",
                one = "actions+=/hamstring,if=rage>200",
            })
            local _, at = G.pressPlus(H, ww.PACK, "one")
            local function set(option, v)
                H.Hekili:SetPackOption({ "packs", ww.PACK, "lists", "entry", option }, v)
            end
            set("actionID", ("%04d"):format(at))
            set("action", "rend")
            set("enabled", true)
            H.Hekili:ReviewPacks() -- as closing the options does
            for _, text in ipairs({
                "boom&",
                "boom&rage",
                "boom&rage>",
                "boom&rage>=buff",
                "boom&rage=buff.battle_shout.down",
            }) do
                flags.boom = nil
                set("criteria", text)
                flags.boom = true
                shows("sunder_armor", 1.5)
            end
            assert.is_true(flags.asked > 0)
        end)
    end)

    describe("the player is told of a fault", function()
        lazy_setup(boot)
        before_each(function()
            flags.boom, flags.asked = nil, 0
        end)

        local TEXT = "an entry in the priority %s (%s, entry %d) has a condition that gives an error. "
            .. "It is skipped while it does. Open the entry to see the error."
        local function told(list, n)
            local all, this = 0, 0
            for _, p in ipairs(H.prints) do
                if p:find("has a condition that gives an error", 1, true) then
                    all = all + 1
                    if p:find(TEXT:format(ww.PACK, list, n), 1, true) then
                        this = this + 1
                    end
                end
            end
            return all, this
        end
        -- the entries of the Action Lists tab shown in red
        local function red(list)
            H.Hekili:EmbedPackOptions()
            H.Hekili:SetPackOption({ "packs", ww.PACK, "listName" }, list)
            local lists = H.Hekili.Options.args.packs.plugins.packages[ww.PACK].args.lists.args
            local out = {}
            for k, v in pairs(lists.actionID.values()) do
                if v:find("|cFFFF0000", 1, true) then
                    out[#out + 1] = tonumber(k)
                end
            end
            table.sort(out)
            return out, lists.listName.values()[list]:find("|cFFFF0000", 1, true) ~= nil
        end

        it("once in chat, once in the warnings, and by its mark" .. vm, function()
            install({ default = "actions+=/rend,if=boom\nactions+=/hamstring,if=boom&rage>1\nactions+=/sunder_armor" })
            H.prints = {}
            shows("rend")
            assert.are.same({ {}, false }, { red("default") })
            flags.boom = true
            shows("sunder_armor", 4)
            assert.are.same({ 1, 1 }, { told("default", 1) })
            local n, records = logged("Error in " .. ww.PACK .. ":default:1 conditions")
            assert.are.same({ 1, 1 }, { n, records })
            assert.are.same({ { 1, 2 }, true }, { red("default") })
            for _, p in ipairs(H.prints) do
                assert.is_nil(p:find("Division by zero", 1, true))
            end
            -- told again after a load, not before
            flags.boom = nil
            shows("rend")
            flags.boom = true
            shows("sunder_armor")
            assert.are.equal(1, (told("default", 1)))
            flags.boom = nil
            H.Hekili:LoadScripts()
            assert.are.same({ {}, false }, { red("default") })
            flags.boom = true
            shows("sunder_armor")
            assert.are.same({ 2, 2 }, { told("default", 1) })
            -- and after an edit of one entry
            flags.boom = nil
            H.Hekili:LoadScript(ww.PACK, "default", 1)
            flags.boom = true
            shows("sunder_armor")
            assert.are.same({ 3, 3 }, { told("default", 1) })
        end)

        it("of an entry moved in the editor by its new place" .. vm, function()
            install({ default = "actions+=/hamstring,if=rage>200\nactions+=/rend,if=boom\nactions+=/sunder_armor" })
            H.prints = {}
            table.insert(
                H.Hekili.DB.profile.packs[ww.PACK].lists.default,
                1,
                table.remove(H.Hekili.DB.profile.packs[ww.PACK].lists.default, 2)
            )
            Sc:SwapScripts(ww.PACK .. ":default:2", ww.PACK .. ":default:1")
            flags.boom = true
            shows("sunder_armor")
            assert.are.same({ 1, 1 }, { told("default", 1) })
            assert.are.same({ 1 }, (red("default")))
            assert.are.equal(ww.PACK .. ":default:2", script("default", 2).ID)
        end)

        it("of the next faulty entry once the first is mended" .. vm, function()
            install({ default = "actions+=/rend,if=boom\nactions+=/hamstring,if=boom&rage>1\nactions+=/sunder_armor" })
            H.prints = {}
            flags.boom = true
            shows("sunder_armor")
            assert.are.same({ 1, 1 }, { told("default", 1) })
            H.Hekili.DB.profile.packs[ww.PACK].lists.default[1].criteria = "rage>200"
            H.Hekili:LoadScript(ww.PACK, "default", 1)
            shows("sunder_armor")
            assert.are.same({ 2, 1 }, { told("default", 2) })
            H.Hekili:LoadScript(ww.PACK, "default", 3) -- one told, still faulty, is not told again
            shows("sunder_armor")
            assert.are.equal(2, (told("default", 2)))
        end)

        it("again after an edit of a pure variable it reads" .. vm, function()
            install({
                default = "actions+=/variable,name=p,pure=1,value=boom\nactions+=/rend,if=variable.p\nactions+=/sunder_armor",
            })
            H.prints = {}
            flags.boom = true
            shows("sunder_armor")
            assert.are.same({ 1, 1 }, { told("default", 2) })
            flags.boom = nil
            H.Hekili.DB.profile.packs[ww.PACK].lists.default[1].value = "boom&time>=0"
            H.Hekili:LoadScript(ww.PACK, "default", 1)
            flags.boom = true
            shows("sunder_armor")
            assert.are.same({ 2, 2 }, { told("default", 2) })
        end)

        -- the lines the old editor's tooltip adds over the entry's conditions
        local function tooltip()
            local AceGUI = H.env.LibStub("AceGUI-3.0")
            local w = AceGUI:Create("HekiliCustomEditor")
            local data = w:GetUserDataTable()
            data.option, data.options = { name = "Conditions" }, { args = {} }
            data.option.arg = function()
                return {}, "default", 1
            end
            data.path, data.appName = { "packs", ww.PACK, "criteria" }, "Hekili"
            data.options.args.packs = { args = { [ww.PACK] = { args = { criteria = data.option } } } }
            local tip, lines = H.ns.Tooltip, {}
            local add = tip.AddLine
            tip.AddLine = function(_, text)
                lines[#lines + 1] = text
            end
            w.editBox.__scripts.OnEnter(w.editBox)
            tip.AddLine = add
            return table.concat(lines, "|")
        end
        it("over the entry's conditions, but not of a recheck or a channel's option" .. vm, function()
            install({ default = "actions+=/rend,if=boom\nactions+=/sunder_armor" })
            flags.boom = true
            Sc:RecheckTimes(script("default", 1), function()
                return S.boom
            end)
            flags.boom = nil
            assert.are.equal("", tooltip()) -- (the tooltip asks the condition once itself)
            flags.boom = true
            Sc:CheckScript(script("default", 1).ID)
            flags.boom = nil
            assert.is_truthy(tooltip():find("Division by zero", 1, true))

            channeled({ default = "actions+=/hamstring,chain=boom\nactions+=/sunder_armor" })
            H.prints = {}
            flags.boom = true
            Sc.Channels[ww.PACK].hamstring.chain()
            flags.boom = nil
            assert.are.equal(0, (told("default", 1)))
            assert.are.same({ 1 }, (red("default")))
            assert.are.equal("", tooltip())
        end)

        it("of a sequence's step by the sequence's own entry" .. vm, function()
            install({
                default = "actions+=/hamstring,if=rage>200\nactions+=/strict_sequence,name=q:rend,if=boom:hamstring\nactions+=/sunder_armor",
            })
            H.prints = {}
            flags.boom = true
            shows("sunder_armor")
            assert.are.same({ 1, 1 }, { told("default", 2) })
            assert.are.same({ 2 }, (red("default")))
            assert.is_string(script("default", 2).ConditionFault) -- the tooltip over the entry
        end)

        it("in a recheck by the mark and the warnings only: the entry is not skipped" .. vm, function()
            install({ default = "actions+=/rend,if=rage=buff.battle_shout.down\nactions+=/sunder_armor" })
            H.prints = {}
            shows("sunder_armor")
            assert.are.equal(0, (told("default", 1)))
            assert.are.same({ 1 }, (red("default")))
        end)
    end)

    it("fails the test it happens in, unless the spec expects it (tests/helpers/stay_loud.lua)" .. vm, function()
        boot()
        install({ default = "actions+=/rend,if=boom\nactions+=/sunder_armor" })
        flags.boom = true
        assert.is_false((Sc:CheckScript(script("default", 1).ID)))
        assert.are.same({}, headless.faults)
        H.faultsExpected = nil
        assert.is_false((Sc:CheckScript(script("default", 1).ID)))
        local seen = headless.faults
        headless.faults = {}
        assert.are.equal(1, #seen)
        assert.is_truthy(seen[1]:find(script("default", 1).ID, 1, true))
    end)

    describe("a raise in the compiler", function()
        lazy_setup(boot)

        it("costs that entry only: every other script of every priority loads" .. vm, function()
            install({ default = "actions+=/rend,if=rage>12345\nactions+=/sunder_armor" })
            local function ids()
                local out = {}
                for id in pairs(Sc.DB) do
                    out[#out + 1] = id
                end
                table.sort(out)
                return out
            end
            local before, emulate = ids(), Sc.EmulateSyntax
            assert.is_true(#before > 100)
            Sc.EmulateSyntax = function(self, p, ...)
                if type(p) == "string" and p:find("12345", 1, true) then
                    error("cannot read this")
                end
                return emulate(self, p, ...)
            end
            H.prints = {}
            H.Hekili:LoadScripts()
            H.Hekili:LoadScripts() -- every options edit loads again
            assert.are.same(before, ids())
            assert.is_false(H.Hekili.LoadingScripts)
            assert.is_truthy(script("default", 1).Error:find("cannot read this", 1, true))
            assert.is_nil(script("default", 2).Error)
            local n = 0
            for _, p in ipairs(H.prints) do
                n = n + (p:find("(default, entry 1) has a condition that gives an error", 1, true) and 1 or 0)
            end
            assert.are.equal(1, n)
            assert.are.same({ 2, 1 }, { logged("cannot read this") }) -- one record, counted per load
            shows("sunder_armor")
            Sc.EmulateSyntax = emulate
            H.Hekili:LoadScripts()
            assert.is_nil(script("default", 1).Error)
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
