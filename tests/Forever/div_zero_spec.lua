-- tests/Forever/div_zero_spec.lua (L2478): the shipped priorities in a harness where a condition's x/0 raises, as in the
-- game (tests/Game/harness/div_zero.lua). Their only divisors that are not a number other than 0 are the ones listed
-- here, so a new one fails until someone has read when it can be 0.
local D = require("Game.harness.div_zero")
local G = require("Forever.helpers.apl_golden")

local error = error -- a state expression runs in the engine's own environment

-- what each divisor is at its least:
local DIVISORS = {
    ["(time+fight_remains)"] = "fight_remains is at least 1 (State.lua)",
    ["debuff.bane_of_doom.duration"] = "the aura's own 60 s, or a running one's length",
    ["action.mind_flay.cast"] = "read while it is channeled: the channel's length",
    ["action.wrack.cast"] = "read while it is channeled: the channel's length",
}

describe("a compiled condition's x/0", function()
    it("is found at the right operand of every division", function()
        for text, want in pairs({
            ["a/b"] = "a/NONZERO(b)",
            ["a / b.c[1].d>2"] = "a /NONZERO( b.c[1].d)>2",
            ["(a+1)/(b-(c+d))*2"] = "(a+1)/NONZERO((b-(c+d)))*2",
            ["a/-b^2/3"] = "a/NONZERO(-b^2)/NONZERO(3)",
            ["a/f(b/c)-1"] = "a/NONZERO(f(b/NONZERO(c)))-1",
            ["a/0.5 and b/.5 or x/safenum(y)"] = "a/NONZERO(0.5) and b/NONZERO(.5) or x/NONZERO(safenum(y))",
            ["-- a/b\nreturn 'c/d'..e/x['/']"] = "-- a/b\nreturn 'c/d'..e/NONZERO(x['/'])",
        }) do
            assert.are.equal(want, (D.rewrite(text)))
        end
    end)

    it("raises in the mode, in a condition, a recheck and an option; the stored text is the shipped one", function()
        local node = { action = "wait", criteria = "10/variable.zero>rage", sec = "10/variable.zero" }
        local out = {}
        for i, mode in ipairs({ false, true }) do
            local H = G.boot("WARRIOR", mode)
            H.faultsExpected = true
            local zero = 5 -- the load's dry run is not the case here
            H.Hekili.Class.variables.zero = function()
                return zero
            end
            local S = H.Hekili.Scripts
            S.DB.x = S.ConvertScript(node, true, "x:default:1")
            zero = 0
            out[i] = { S.DB.x.Emulated, S.DB.x.RecheckScript, S.DB.x.ModEmulates.sec }
            assert.is_nil(S.DB.x.Error)
            assert.are.equal(not mode, S:CheckScript("x"))
            assert.are.equal(not mode, (pcall(S.DB.x.Recheck)))
            assert.are.equal(not mode, (pcall(S.DB.x.Modifiers.sec)))
            assert.are.equal(mode and 1 or 0, S.Faults)
        end
        assert.are.same(out[1], out[2])
    end)

    it("while the line loads is no error: the line is asked again in play", function()
        local H = G.boot("WARRIOR", true)
        H.faultsExpected = true
        local S, st = H.Hekili.Scripts, H.Hekili.State
        local sunder = st.debuff.sunder_armor
        for text, want in pairs({
            ["10/debuff.sunder_armor.stack<6"] = true,
            ["(10/debuff.sunder_armor.stack)<6"] = true,
            ["((10/debuff.sunder_armor.stack)<6)+1=2"] = true,
            ["(0/debuff.sunder_armor.stack)&time>=0"] = false, -- a 0 beside `&` is a no, whatever the load read
            ["floor(10/debuff.sunder_armor.stack)<6"] = true,
        }) do
            S.DB.x = S.ConvertScript({ action = "rend", criteria = text }, true, "x:default:1")
            local n = S.Faults
            assert.is_nil(S.DB.x.Error, text)
            assert.is_nil(S.DB.x.Fault, text)
            assert.is_false((S:CheckScript("x")), text)
            assert.are.equal(n + 1, S.Faults)
            sunder.count, sunder.expires, sunder.applied = 3, st.query_time + 20, st.query_time - 1
            assert.are.equal(3, sunder.stack)
            assert.are.equal(want, S:CheckScript("x"), text)
            sunder.count, sunder.expires, sunder.applied = 0, 0, 0
            assert.is_false((S:CheckScript("x")), text)
        end
        -- any other raise there stays an error
        S.DB.x = S.ConvertScript({ action = "rend", criteria = "rage+nothing.at_all>1" }, true, "x:default:1")
        assert.is_string(S.DB.x.Error)
        for id in pairs(S.DB) do
            assert.is_nil(id ~= "x" and S.DB[id].Fault or nil, id)
        end
    end)

    it("while the line loads does not change what the line means", function()
        local H = G.boot("WARRIOR", true)
        H.faultsExpected = true
        local S, st = H.Hekili.Scripts, H.Hekili.State
        local sunder = st.debuff.sunder_armor
        local function stacks(n)
            sunder.count, sunder.expires, sunder.applied = n, n > 0 and st.query_time + 20 or 0, st.query_time - 1
        end
        for text, want in pairs({
            ["!floor(10/debuff.sunder_armor.stack)<=6"] = false,
            ["(180/debuff.sunder_armor.stack)-1<?30>25"] = true,
            ["(180%debuff.sunder_armor.stack)-1<?30>25"] = true,
            ["!(10/debuff.sunder_armor.stack)>4"] = "Error", -- a yes or no against a number, behind the zero
        }) do
            local texts = {}
            for i, n in ipairs({ 0, 3 }) do
                stacks(n)
                local s = S.ConvertScript({ action = "rend", criteria = text }, true, "x:default:" .. i)
                S.DB["x:default:" .. i] = s
                texts[i] = { s.Emulated, s.RecheckScript, s.Error, s.ConditionFault }
            end
            assert.are.same(texts[2], texts[1], text)
            stacks(3)
            for i = 1, 2 do
                local id = "x:default:" .. i
                local got = S.DB[id].Error and "Error" or S:CheckScript(id)
                assert.are.equal(want, got, text)
            end
        end
    end)

    it("while the line loads is asked for as a product, strings as they are", function()
        local H = G.boot("WARRIOR", true)
        H.faultsExpected = true
        local load, asked = H.Hekili.Loadstring, {}
        function H.Hekili:Loadstring(str)
            asked[str] = true
            return load(self, str)
        end
        H.Hekili.Scripts.ConvertScript(
            { action = "rend", criteria = "(10/debuff.sunder_armor.stack%7)<6&'a/b'!='x%y'&\"it's/2\"!=1" },
            true,
            "o'x/y:default:1"
        )
        assert.is_true(
            asked["-- o'x/y:default:1\nreturn safebool( (10*debuff.sunder_armor.stack*7)<6 and 'a/b'~='x%y' and \"it's/2\"~=1 )"]
        )
    end)

    it("in a pure variable gives an edited line the text of a full load", function()
        local H = G.boot("WARRIOR", true)
        H.faultsExpected = true
        local S, st = H.Hekili.Scripts, H.Hekili.State
        local lines = H.Hekili:ParseActionList(
            "actions+=/variable,name=p,pure=1,value=10/debuff.sunder_armor.stack\n"
                .. "actions+=/rend,if=!(variable.p+1)<=6|(variable.p*2)-1<?30>25",
            true
        )
        H.Hekili.DB.profile.packs[H.PACK].lists = { precombat = {}, default = lines }
        local load, during = H.Hekili.LoadScript, 0
        function H.Hekili:LoadScript(...)
            load(self, ...)
            during = during + 1
            assert.is_true(self.LoadingScripts) -- a line inside a full load leaves it a full load
        end
        H.Hekili:LoadScripts()
        H.Hekili.LoadScript = load
        assert.is_true(during > 10)
        st.system.packName = H.PACK
        assert.is_string(S.PackInfo[H.PACK].pure.p)
        local id = H.PACK .. ":default:2"
        local want = { S.DB[id].Emulated, S.DB[id].RecheckScript, S.DB[id].Error }
        for _, n in ipairs({ 0, 3 }) do
            local sunder = st.debuff.sunder_armor
            sunder.count, sunder.expires, sunder.applied = n, st.query_time + 20, st.query_time - 1
            H.Hekili:LoadScript(H.PACK, "default", 2)
            assert.is_falsy(H.Hekili.LoadingScripts)
            assert.are.same(want, { S.DB[id].Emulated, S.DB[id].RecheckScript, S.DB[id].Error })
        end
    end)

    it("or any other raise in a pure variable leaves an edited line the terms of a full load", function()
        local H = G.boot("WARRIOR", true)
        H.faultsExpected = true
        local S = H.Hekili.Scripts
        H.Hekili.Class.kit:RegisterStateExpr("odd_one", function()
            error("not now")
        end)
        local lines = H.Hekili:ParseActionList(
            "actions+=/variable,name=p,pure=1,value=odd_one\nactions+=/rend,if=variable.p>5",
            true
        )
        H.Hekili.DB.profile.packs[H.PACK].lists = { precombat = {}, default = lines }
        H.Hekili.State.system.packName = H.PACK
        local id = H.PACK .. ":default:2"
        for i = 1, 2 do
            if i == 1 then
                H.Hekili:LoadScripts()
            else
                H.Hekili:LoadScript(H.PACK, "default", 2)
            end
            assert.is_function(S.DB[id].Elements["variable.p"])
            assert.are.same({ "p" }, S.DB[id].Variables)
        end
    end)

    it("is known by the client's own words, and nothing wider", function()
        local H = G.boot("WARRIOR")
        H.faultsExpected = true
        local S, st = H.Hekili.Scripts, H.Hekili.State
        local says, delay = nil, st.delay
        H.Hekili.Class.kit:RegisterStateExpr("odd_one", function()
            if says then
                st.delay = 7
                error(says)
            end
            return 1
        end)
        for text, isError in pairs({
            ["Division by zero"] = false,
            ["attempt to perform 'n%%0', or by zero"] = true,
            ["below zero"] = true,
            ["Division by zero is not this"] = true,
        }) do
            says = text
            local s = S.ConvertScript({ action = "rend", criteria = "odd_one>5" }, true, "x:default:1")
            assert.are.equal(isError, s.Error ~= nil, text)
            -- and the load leaves the state as it was: what the read moved, and what an unset variable reads
            assert.are.equal(delay, st.delay)
            assert.are.equal(0, st.variable.nobody)
        end
    end)

    for _, c in ipairs(G.classes()) do
        it("is in no shipped line of " .. c.class, function()
            local plain, H = G.boot(c.class), G.boot(c.class, true)
            local S, st = H.Hekili.Scripts, H.Hekili.State
            local ids = {}
            for id in pairs(S.DB) do
                ids[#ids + 1] = id
            end
            table.sort(ids)
            assert.is_true(#ids > 10)
            local reads = {}
            for _, id in ipairs(ids) do
                local a, b = plain.Hekili.Scripts.DB[id], S.DB[id]
                -- the compiler runs the terms as it loads, so a raise there would give the game another text
                assert.are.same({ a.Error, a.Emulated, a.RecheckScript }, { b.Error, b.Emulated, b.RecheckScript }, id)
                assert.are.same(a.ModEmulates, b.ModEmulates, id)
                local texts = { b.Emulated or "", b.RecheckScript or "" }
                for _, t in pairs(b.ModEmulates or {}) do
                    texts[#texts + 1] = tostring(t)
                end
                for _, t in ipairs(texts) do
                    assert.is_nil(t:find("%", 1, true), id .. ": a modulo; can its divisor be 0?")
                    local _, divisors = D.rewrite(t)
                    for _, d in ipairs(divisors) do
                        d = d:gsub("%s", "")
                        assert.is_true((tonumber(d) or 0) ~= 0 or DIVISORS[d] ~= nil, id .. ": can " .. d .. " be 0?")
                        reads[id] = reads[id] or not tonumber(d)
                    end
                end
            end
            -- the lines with such a divisor, in the states a fight goes through
            local function ask(when)
                st.reset()
                for id in pairs(reads) do
                    local s = S.DB[id]
                    S:CheckScript(id)
                    S:RecheckTimes(s, s.Recheck or function() end)
                    for _, m in pairs(s.Modifiers or {}) do
                        assert.is_true(pcall(m), when .. ": " .. id)
                    end
                end
                assert.are.equal(0, S.Faults, when)
            end
            ask("login")
            H.ctl.inRange.target, H.ctl.level.target = true, 60
            H.Fire("PLAYER_TARGET_CHANGED")
            ask("a target")
            H.ctl.combat = true
            H.Fire("PLAYER_REGEN_DISABLED")
            ask("the pull")
            for _, health in ipairs({ 100, 40, 1, 0 }) do
                H.ctl.healthPlain = true
                H.ctl.unitHealth.target, H.ctl.unitHealthMax.target = health, 100
                H.ctl.now = H.ctl.now + 3
                H.RunTimers(H.ctl.now)
                ask("target at " .. health)
            end
            H.ctl.exists.target = false
            H.Fire("PLAYER_TARGET_CHANGED")
            ask("no target")
            H.ctl.combat = false
            H.Fire("PLAYER_REGEN_ENABLED")
            ask("after the fight")
        end)
    end
end)
