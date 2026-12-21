-- tests/Forever/options_reimport_spec.lua (lane APL-FIX-121, review item 3): a priority's Import button (Options.lua,
-- the pack's `reimport`) replaces its lists; a list the new text calls is walked at once, while the options stay open
-- (the walk's list and entry caches, UI.lua ReviewPacks, were rebuilt only when the options closed).
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

-- the first node named `key` under `t` (an options tree)
local function find(t, key, seen)
    seen = seen or {}
    if type(t) ~= "table" or seen[t] then
        return nil
    end
    seen[t] = true
    if rawget(t, key) ~= nil then
        return t[key]
    end
    for _, v in pairs(t) do
        local got = find(v, key, seen)
        if got then
            return got
        end
    end
end

describe("a priority's Import button", function()
    local function run()
        local H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
        local Hk = H.Hekili
        H.ctl.inRange.target, H.ctl.level.target = true, 60
        H.Fire("PLAYER_TARGET_CHANGED")
        H.Fire("PLAYER_REGEN_DISABLED")
        Hk:EmbedPackOptions()
        local p = Hk.DB.profile.packs[ww.PACK]
        p.profile = "actions=call_action_list,name=more\nactions.more=berserker_stance\n"
        -- this priority's node (keyed by its name), then its button: every priority has one
        local node = assert(find(Hk.Options.args.packs, ww.PACK), "no options node for " .. ww.PACK)
        local btn = assert(find(node, "reimport"), "no reimport button")
        btn.func()
        assert.is_true(Hk.Engine.Subscribe("Primary", function() end))
        for c = 1, 3 do
            assert(headless.cycle(H, H.ctl.now + 0.2 * c))
        end
        assert.are.same({}, H.errors)
        local rec = Hk.Engine.Output.Primary.recs[1]
        return { rec and rec.actionName, rec and rec.listName }
    end

    for _, vm in ipairs({ "", " #puc" }) do -- make test's LuaJIT pass runs the first, its PUC pass the second
        it("walks a list the imported text calls at once, with the options still open" .. vm, function()
            assert.are.same({ "berserker_stance", "more" }, run())
        end)
    end
end)
