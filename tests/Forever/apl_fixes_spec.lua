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
        -- shortcut: with the import's precombat list (one disabled wait) the harness's display shows nothing, in
        -- combat too, so it is dropped; keep it once that is understood
        lists.precombat = nil
        pack.lists = lists
        local e0 = #H.errors
        local ok, err = pcall(Hk.LoadScripts, Hk)
        -- a shown display, subscribed after each load: Update walks the default list
        Hk.Engine.Subscribe("Primary", function() end)
        local errs = {}
        for k = e0 + 1, #H.errors do
            errs[#errs + 1] = H.errors[k]
        end
        return ok, err, errs
    end

    -- the keys a reader takes from one action only sit on that action (Core.lua's wait, pool_resource, list calls)
    local HOST = { sec = "wait", extra_amount = "pool_resource" }

    it("an empty option loads every line after it and runs (L2412)" .. vm, function()
        for _, key in ipairs(G.KEYS) do
            -- line 1 holds the empty option and fails (if=0), so the walk goes on past the list call to line 4
            local first = key == "strict_if" and "heroic_strike,if=0"
                or ("%s,%s=,if=0"):format(HOST[key] or "heroic_strike", key)
            local call = key == "strict_if" and "call_action_list,name=more,strict_if=" or "call_action_list,name=more"
            local text = ("actions=%s\nactions+=/variable,name=v,value=\nactions+=/%s\n"):format(first, call)
                .. "actions+=/berserker_stance\nactions.more=heroic_strike,if=variable.v\n"
            local ok, err, errs = load(text)
            assert(ok, key .. "= raised in LoadScripts: " .. tostring(err))
            assert.are.same({}, errs, key .. "=")
            for _, id in ipairs({ "default:1", "default:2", "default:3", "default:4", "more:1" }) do
                local s = Hk.Scripts.DB[H.PACK .. ":" .. id]
                assert(s, key .. "=: no script " .. id)
                for m in pairs(s.Modifiers or {}) do
                    assert(not tostring(m):match("^error:"), key .. "=: " .. id .. " holds " .. tostring(m))
                end
            end
            local e0, out = #H.errors, Hk.Engine.Output.Primary
            for c = 1, 3 do
                assert(headless.cycle(H, H.ctl.now + 0.2 * c))
            end
            assert.are.same({}, { unpack(H.errors, e0 + 1) }, key .. "= at run time")
            local rec = out.recs[1]
            assert.are.same(
                { "berserker_stance", "default", 4 },
                { rec and rec.actionName, rec and rec.listName, rec and rec.action },
                key .. "=: the walk did not reach line 4"
            )
        end
    end)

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
end

describe("the APL compile fixes", function()
    body("")
end)
describe("the APL compile fixes", function()
    body(" #puc")
end)
