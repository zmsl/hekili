-- tests/Forever/cdm_layout_panel_spec.lua (lane C5): the managed layout's glue in Options.lua, headless. With no saved
-- table nothing runs (the harness never opts in); a saved pending manage is checked from login with the options never
-- opened (a 1 s timer while the check waits, one chat line when it fails); a refusal shows on the panel and writes
-- nothing. The module itself: cdm_layout_spec.lua.
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

describe("the managed Cooldown Manager layout's panel glue", function()
    local H, said

    local function boot(saved)
        H = headless.new({ character = ww.character(), pack = ww.PACK, cdmLayout = saved })
        said = {}
        local print = H.Hekili.Print
        H.Hekili.Print = function(self, msg, ...)
            said[#said + 1] = msg
            return print(self, msg, ...)
        end
        return H.ns.CdmPanel, H.ns.CdmLayout
    end

    local function seconds(n)
        for _ = 1, n do
            H.ctl.now = H.ctl.now + 1
            H.RunTimers(H.ctl.now)
        end
    end

    it("does nothing for a player who never opted in", function()
        local P, M = boot(nil)
        assert.is_false(P.Store())
        assert.is_false(M.Holds(P.Store()))
        assert.are.same({ "player" }, { M.Mode() })
        assert.are.equal("", P.ModeText())
        assert.is_false(P.ArrangeHidden())
        assert.are.equal("Let Hekili arrange the Cooldown Manager", P.ArrangeName())
        seconds(30)
        assert.is_false(M.Checking())
        assert.are.same({}, said)
        assert.is_nil(H.env.HekiliCDMLayout)
        assert.are.same({}, headless.unexpected(H, "login"))
    end)

    it(
        "checks a saved pending manage from login with the options never opened, and says once that it failed",
        function()
            local saved = { pending = "manage", orig = "", tag = 11, id = 1, name = "Hekili", lay = {}, bars = { 901 } }
            local P, M = boot(saved)
            assert.are.equal(saved, P.Store())
            assert.are.same({ "pending", "checking" }, { M.Mode() }) -- the harness client's store reads nothing
            assert.is_true(M.Checking())
            assert.are.same({}, said)
            seconds(25)
            assert.are.same({ "player", "check-failed" }, { M.Mode() })
            assert.is_false(M.Checking())
            assert.are.equal("failed", saved.state)
            assert.are.equal(1, #said)
            assert.is_truthy(said[1]:find("did not take", 1, true))
            assert.are.equal("Use the Hekili layout", P.ArrangeName())
            P.Refresh()
            seconds(5)
            assert.are.equal(1, #said) -- never twice for the same state
        end
    )

    it("shows a refusal on the panel and writes nothing", function()
        local P, M = boot(nil)
        P.Act("Manage") -- the harness client has no layout store to read
        assert.are.equal("This game client has no Cooldown Manager layout support: nothing was changed.", P.ModeText())
        assert.are.same({}, P.Store())
        assert.are.same({ false }, { M.Pending() })
        assert.are.same({ "player" }, { M.Mode() })
    end)

    it("words a pending restore as a restore, not as the manage", function()
        local P, M = boot(nil)
        M.Mode = function()
            return "pending", "reload"
        end
        M.Pending = function()
            return true, "restore"
        end
        assert.are.equal("Your own layout is written back. Reload to finish.", P.ModeText())
        M.Pending = function()
            return true, "manage"
        end
        assert.is_truthy(P.ModeText():find("Reload to switch to it", 1, true))
    end)

    it("re-reads the layout only for the Cooldown Manager's own CVar", function()
        local P, M =
            boot({ pending = "manage", orig = "", tag = 11, id = 1, name = "Hekili", lay = {}, bars = { 901 } })
        local n = 0
        local update = M.Update
        M.Update = function(...)
            n = n + 1
            return update(...)
        end
        H.Fire("CVAR_UPDATE", "SomeOtherAddonsCVar", "1")
        assert.are.equal(0, n)
        H.Fire("CVAR_UPDATE", "cooldownViewerEnabled", "0")
        assert.are.equal(1, n)
    end)
end)
