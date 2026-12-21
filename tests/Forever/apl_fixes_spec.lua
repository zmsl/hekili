-- tests/Forever/apl_fixes_spec.lua (lane APL-FIX-121): two APL compile faults T0 found, held fixed on both VMs.
-- L2412: an option with nothing after `=` (value=, sec=, line_cd=, ...) raised in ConvertScript and stopped LoadScripts
-- for every later line; now an empty option is no option, and the priority loads and runs.
-- L2414: Scripts.lua's "(loadstring-n)" error built its "From:" text in a mistyped global, so each message carried
-- every earlier one of the session.
local G = require("Forever.helpers.apl_golden")
local headless = require("Game.harness.headless")

local function body(vm)
    local H, Hk, pack, saved

    setup(function()
        H = G.boot(G.SYNTH_CLASS)
        Hk = H.Hekili
        pack = Hk.DB.profile.packs[H.PACK]
        saved = pack.lists
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        H.Fire("PLAYER_REGEN_DISABLED")
    end)

    teardown(function()
        pack.lists = saved
        Hk:LoadScripts()
    end)

    -- the booted character's own priority with `text` as its lists, loaded; the errors it caused
    local function load(text)
        local lists = assert(select(2, assert(pcall(Hk.ImportSimcAPL, Hk, nil, nil, text))))
        pack.lists = lists
        local e0 = #H.errors
        local ok, err = pcall(Hk.LoadScripts, Hk)
        if ok then
            Hk:ReviewPacks() -- marks the new lists active (a called list is walked only then)
        end
        Hk.Engine.Subscribe("Primary", function() end) -- a shown display: Update walks the lists
        local errs = {}
        for k = e0 + 1, #H.errors do
            errs[#errs + 1] = H.errors[k]
        end
        return ok, err, errs
    end

    -- the keys a reader takes from one action only sit on that action (Core.lua's wait, pool_resource, list calls)
    local HOST = { sec = "wait", extra_amount = "pool_resource" }

    -- three display cycles; the first recommendation and, per script ID, what its conditions answered
    local function walk()
        local scripts, answers, e0 = Hk.Scripts, {}, #H.errors
        local check = scripts.CheckScript
        scripts.CheckScript = function(self, id, action, elem, ...)
            local r = check(self, id, action, elem, ...)
            if not elem then
                answers[id:gsub("^.*:(%w+:%d+)$", "%1")] = r
            end
            return r
        end
        local ok, err = true, nil
        for c = 1, 3 do
            if ok then
                ok, err = headless.cycle(H, H.ctl.now + 0.2 * c)
            end
        end
        scripts.CheckScript = check
        assert(ok, err)
        local rec = Hk.Engine.Output.Primary.recs[1]
        return { rec and rec.actionName, rec and rec.listName, rec and rec.action },
            answers,
            { unpack(H.errors, e0 + 1) }
    end

    it("an empty option loads every line after it and runs (L2412)" .. vm, function()
        for _, key in ipairs(G.KEYS) do
            -- line 1 holds the empty option and fails (if=0); the called list reads variable.v (value= empty)
            local first = key == "strict_if" and "heroic_strike,if=0"
                or ("%s,%s=,if=0"):format(HOST[key] or "heroic_strike", key)
            local call = key == "strict_if" and "call_action_list,name=more,strict_if=" or "call_action_list,name=more"
            local text = ("actions=%s\nactions+=/variable,name=v,value=\nactions+=/%s\n"):format(first, call)
                .. "actions+=/heroic_strike\nactions.more=heroic_strike,if=variable.v\n"
                .. "actions.more+=/berserker_stance,if=!variable.v\n"
            local ok, err, errs = load(text)
            assert(ok, key .. "= raised in LoadScripts: " .. tostring(err))
            assert.are.same({}, errs, key .. "=")
            for _, id in ipairs({ "default:1", "default:2", "default:3", "default:4", "more:1", "more:2" }) do
                local s = Hk.Scripts.DB[H.PACK .. ":" .. id]
                assert(s, key .. "=: no script " .. id)
                for m in pairs(s.Modifiers or {}) do
                    assert(not tostring(m):match("^error:"), key .. "=: " .. id .. " holds " .. tostring(m))
                end
            end
            local rec, _, runErrs = walk()
            assert.are.same({}, runErrs, key .. "= at run time")
            assert.are.same({ "berserker_stance", "more", 2 }, rec, key .. "=: the pick is not the called list's")
        end
    end)

    it(
        "an empty sec= on a wait and extra_amount= on a pool_resource are read when the line passes (L2412)" .. vm,
        function()
            for _, line in ipairs({ "wait,sec=,if=1", "pool_resource,for_next=1,extra_amount=,if=1" }) do
                local ok, err, errs = load("actions=" .. line .. "\nactions+=/berserker_stance\n")
                assert(ok, line .. " raised in LoadScripts: " .. tostring(err))
                assert.are.same({}, errs, line)
                local _, answers, runErrs = walk()
                assert.are.same({}, runErrs, line .. " at run time")
                assert.is_true(answers["default:1"], line .. ": the line never passed")
            end
        end
    )

    it("a compile error's From: holds its own expression only (L2414)" .. vm, function()
        local bad = "actions=battle_stance,if=prev.1.battle_stance)>buff.battle_stance.up\n"
        local _, _, errs = load(bad .. "actions+=/defensive_stance,if=prev.1.defensive_stance)>buff.battle_stance.up\n")
        local n = 0
        for _, e in ipairs(errs) do
            local from = e:match("%(loadstring%-n%)\n\nFrom: (.*)$")
            if from then
                n = n + 1
                -- one EmulateSyntax tree, innermost first: its [i] count down to 1 once
                local prev = math.huge
                for line in (from .. "\n"):gmatch("(.-)\n") do
                    local i = tonumber(line:match("^%[(%d+)%] "))
                    assert(i and i < prev, "From: carries an earlier error's tree:\n" .. e)
                    prev = i
                end
            end
        end
        assert(n >= 2, "expected two or more (loadstring-n) errors, got " .. n)
        assert.is_nil(rawget(H.env, "treeToString"))
    end)

    it("a window or sequence line with extra keys names them all, in sorted order (L2422)" .. vm, function()
        local function texts(lists)
            local out = {}
            for _, e in ipairs(Hk.Scripts.CheckWindows(lists, "T0 L2422").errors) do
                out[#out + 1] = e.code .. " " .. e.text
            end
            table.sort(out)
            return out
        end
        assert.are.same(
            {
                "E4 close_window takes only name= and if= (for_next=, line_cd=, zeta=)",
                "E4 open_window takes only name= and if= (line_cd=)",
                "E7 a window entry does not take alpha=, zeta=",
                "E7 sequence does not take hold_off_gcd=, zeta=",
            },
            texts({
                windows = { { action = "window", window_name = "w", duration = "5", zeta = "1", alpha = "1" } },
                default = {
                    { action = "open_window", window_name = "w", line_cd = "1" },
                    { action = "close_window", window_name = "w", zeta = "1", for_next = "1", line_cd = "2" },
                    {
                        action = "sequence",
                        window_name = "s",
                        zeta = "1",
                        hold_off_gcd = "1",
                        steps = { { action = "heroic_strike" } },
                    },
                },
            })
        )
    end)

    it(
        'a line made with "+" (it holds a number key) is checked by its own options only (C1 review B1)' .. vm,
        function()
            -- the "+" button inserts { {} } (Options.lua newActionBtn): key 1 is no option a player wrote
            local function check(kind, extra)
                local e = { {}, action = kind, window_name = "w" }
                for _, k in ipairs(extra) do
                    e[k] = "1"
                end
                local lists = { default = { e } }
                if kind == "window" then
                    e.duration = "5"
                    lists = { windows = { e }, default = {} }
                elseif kind:find("sequence", 1, true) then
                    e.steps = { { action = "heroic_strike" } }
                else
                    lists.windows = { { action = "window", window_name = "w", duration = "5" } }
                end
                local out = {}
                for i, r in ipairs(Hk.Scripts.CheckWindows(lists, "B1").errors) do
                    out[i] = r.code .. " " .. r.text
                end
                return out
            end
            local E7 = "E7 %s does not take %s"
            local E4 = "E4 %s takes only name= and if= (%s)"
            for kind, f in pairs({
                window = { E7, "a window entry" },
                sequence = { E7, "sequence" },
                strict_sequence = { E7, "strict_sequence" },
                open_window = { E4, "open_window" },
                close_window = { E4, "close_window" },
            }) do
                assert.are.same({}, check(kind, {}), kind)
                assert.are.same({ f[1]:format(f[2], "line_cd=") }, check(kind, { "line_cd" }), kind)
                assert.are.same({ f[1]:format(f[2], "alpha=, zeta=") }, check(kind, { "zeta", "alpha" }), kind)
            end
        end
    )

    it('every script loads after "+", Heroic Strike, Use Off GCD, then Open Window (C1 review B1)' .. vm, function()
        pack.lists = saved
        Hk:LoadScripts()
        local function count()
            local n = 0
            for _ in pairs(Hk.Scripts.DB) do
                n = n + 1
            end
            return n
        end
        local before = count()
        local entry, at = G.pressPlus(H, H.PACK, "default")
        local function set(option, v)
            Hk:SetPackOption({ "packs", H.PACK, "lists", "entry", option }, v)
        end
        set("actionID", ("%04d"):format(at))
        set("action", "heroic_strike")
        set("use_off_gcd", true)
        local ok, err = pcall(set, "action", "open_window")
        local loaded, loading = count(), Hk.LoadingScripts
        local script = Hk.Scripts.DB[H.PACK .. ":default:" .. at]
        table.remove(saved.default, at) -- the shared profile as it was, before anything is asserted
        Hk.LoadingScripts = false
        Hk:LoadScripts()
        assert(ok, err)
        assert.are.same({ {}, action = "open_window", use_off_gcd = 1 }, entry)
        assert.is_false(loading)
        assert.are.equal(before + 1, loaded)
        assert.are.equal("E4: open_window takes only name= and if= (use_off_gcd=)", script.Error)
    end)
end

describe("the APL compile fixes", function()
    body("")
end)
describe("the APL compile fixes", function()
    body(" #puc")
end)
