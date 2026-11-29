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

    it("names the aura taken off the Hekili layout's bars, once in chat, and offers the update", function()
        local P, M = boot({ state = "managed", orig = "", tag = 11, id = 1, name = "Hekili", lay = {}, bars = { 901 } })
        local missing = false
        M.Update = function()
            missing = true
        end
        M.Mode = function()
            if missing then
                return "drift", "missing"
            end
            return "managed"
        end
        M.Missing = function()
            return { 901 }
        end
        said = {}
        P.Refresh()
        P.Refresh()
        assert.are.equal(1, #said)
        assert.is_truthy(said[1]:find("901", 1, true))
        assert.is_truthy(said[1]:find("Update or Restore", 1, true))
        assert.are.equal(said[1], P.ModeText())
        assert.are.equal("Update the Hekili layout", P.ArrangeName())
        assert.is_false(P.ArrangeHidden())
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

    describe("the reload popup", function()
        local P, M, shown, reloads
        local function setup(ok, pending)
            P, M = boot(nil)
            shown, reloads = {}, 0
            H.env.StaticPopup_Show = function(which)
                shown[#shown + 1] = which
            end
            H.env.ReloadUI = function()
                reloads = reloads + 1
            end
            local function write()
                return ok, not ok and "cdm-combat" or nil
            end
            M.Manage, M.Restore = write, write
            M.Pending = function()
                return pending, "manage"
            end
        end

        it("shows after a successful arrange and after a restore; its accept calls ReloadUI straight", function()
            setup(true, true)
            P.Act("Manage")
            P.Act("Restore")
            assert.are.same({ "HEKILI_CDM_RELOAD", "HEKILI_CDM_RELOAD" }, shown)
            local d = H.env.StaticPopupDialogs.HEKILI_CDM_RELOAD
            assert.are.equal("Reload now", d.button1)
            assert.are.equal("Later", d.button2)
            local dialog = {} -- over the options window (FULLSCREEN_DIALOG, SetToplevel): TOOLTIP, as AceConfigDialog's popup
            function dialog:SetFrameStrata(st)
                self.strata = st
            end
            function dialog:SetFrameLevel(n)
                self.level = n
            end
            d.OnShow(dialog)
            assert.are.same({ "TOOLTIP", 3000 }, { dialog.strata, dialog.level })
            d.OnAccept()
            assert.are.equal(1, reloads)
        end)

        it(
            "is not shown after a refused write, or with no reload pending (a combat write is refused the same way)",
            function()
                setup(false, true)
                P.Act("Manage")
                assert.are.same({}, shown)
                setup(true, false)
                P.Act("Restore")
                assert.are.same({}, shown)
            end
        )
    end)
end)
