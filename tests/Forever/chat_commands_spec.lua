-- tests/Forever/chat_commands_spec.lua: the /hekili command table is readable (the wiki's Slash-Commands table walks it,
-- tools/wiki/collect/commands.lua), and a command reached through an alias still runs.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

describe("the /hekili command table", function()
    local H

    setup(function()
        H = headless.new({ character = ww.character(), pack = ww.PACK })
        assert.are.same({}, H.loadErrors)
    end)

    it("lists every handler and the three alias maps", function()
        local cc = H.ns.ChatCommands
        local names = {}
        for k, v in pairs(cc.handlers) do
            assert.are.equal("function", type(v), k)
            names[#names + 1] = k
        end
        table.sort(names)
        assert.are.same({
            "disable",
            "dotinfo",
            "enable",
            "fix",
            "lock",
            "move",
            "priority",
            "profile",
            "recover",
            "set",
            "skeleton",
            "snapshot",
            "spec",
            "stress",
            "uikit",
            "unlock",
        }, names)
        assert.are.equal("snapshot", cc.aliases[1].snap)
        assert.are.equal("cooldowns", cc.aliases[2].cd)
        assert.are.equal("automatic", cc.aliases[3].auto)
    end)

    it("runs a command reached through an alias", function()
        local p = H.Hekili.DB.profile
        local before = p.toggles.cooldowns.value
        H.Hekili:CmdLine("set cds")
        assert.are.equal(not before, p.toggles.cooldowns.value)
    end)

    -- (L2169) `/hekili set` lists what a setting's page would show: its own `hidden`, never the wrapper the kit page
    -- puts on every old entry while it shows (SettingsPageView P.Host)
    it("lists a setting the page hosts, and leaves out one whose own hidden is true", function()
        local settings = H.Hekili.Engine.Registry.Settings(H.Hekili.State.spec.id)
        local core = { args = {} }
        for _, s in ipairs(settings) do
            core.args[s.name] = s.info
        end
        local mine = { type = "toggle", name = "Never Shown", hidden = true }
        settings[#settings + 1] = { name = "doc1_never_shown", info = mine }
        core.args.doc1_never_shown = mine
        H.ns.SettingsPage.Host(core, H.Hekili.State.spec.id)
        local out = {}
        local print = rawget(H.Hekili, "Print")
        H.Hekili.Print = function(_, s)
            out[#out + 1] = s
        end
        H.Hekili:CmdLine("set")
        H.Hekili.Print = print
        settings[#settings] = nil
        local text = table.concat(out, "\n")
        assert.truthy(text:find("wowsims_stance_dance", 1, true))
        assert.falsy(text:find("doc1_never_shown", 1, true))
    end)
end)
