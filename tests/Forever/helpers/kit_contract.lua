-- tests/Forever/helpers/kit_contract.lua (APL editor plan, lane K0): one fresh headless client for a kit contract test
-- (design §8.1 V1-V4, V8). C.sealed(fn, own) runs fn with the addon global, ns.Apl and ns.L absent, every TOC saved
-- variable, the namespace and the addon table watched, then drains the deferred work (C_Timer, OnUpdate) inside the
-- same run, so a write put off to the next frame is refused too (L2436 d). Text tokens come from a resolver made here,
-- never the addon's. A fresh client per test: every frame the run makes is its own (L2436 a).
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")

local M = {}

-- a caller's resolver over the core's pure text half: {spell:id} shows as "<spell id>"
local function resolver(core)
    local kinds, plain = {}, {}
    return {
        ResolveTokensWith = core.ResolveTokensWith,
        RegisterToken = function(_, kind, fn, plainFn)
            kinds[kind], plain[kind] = fn, plainFn
        end,
        ResolveTokens = function(self, text, mode)
            return self:ResolveTokensWith(mode == "plain" and plain or kinds, text)
        end,
        GetSpellLinkWithTexture = function(_, id)
            return "<spell " .. id .. ">"
        end,
        ZoomedTextureWithText = function(_, _, name)
            return "<" .. name .. ">"
        end,
    }
end
M.resolver = resolver

--- The game facade's trace logger reads the addon global (Hekili.lua's `log`); it is the facade's, not the kit's, so a
--- run without the global gets a silent one.
function M.quiet(H)
    H.ns.VirtualState.SetLog({
        active = function()
            return false
        end,
        write = function() end,
    })
end

--- The TOC's SavedVariables names.
function M.saved()
    local names = {}
    for line in io.lines("src/Hekili/Hekili.toc") do
        local list = line:match("^## SavedVariables%a*: (.+)$")
        for name in (list or ""):gmatch("[%w_]+") do
            names[#names + 1] = name
        end
    end
    return names
end

function M.new()
    local H = headless.new({ character = ww.character(), pack = ww.PACK })
    assert(#H.loadErrors == 0, "the addon did not load")
    H.FontMetrics(7, 14)
    local C = { H = H, K = H.ns.UIKit, AceGUI = H.env.LibStub("AceGUI-3.0"), env = H.env }
    C.W = H.WowUI().use("scripts").use("keys").use("tooltip").use("templates").use("sealed")
    C.K.UseResolver(resolver(H.Hekili))
    M.quiet(H)

    --- A plain shown frame of `w` x `h` at the screen's top left plus (x, y): a caller's window.
    function C.host(w, h, x, y)
        local f = H.env.CreateFrame("Frame", nil, H.env.UIParent)
        f:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", x or 0, -(y or 0))
        f:SetSize(w, h)
        f:Show()
        return f
    end

    --- What is due now and in the next second: timers, OnUpdate, OnSizeChanged.
    function C.drain()
        C.W.settle()
        C.W.tick()
        H.RunTimers(H.env.GetTime() + 1)
        C.W.tick()
        C.W.settle()
    end

    --- `fn` sealed; `own` the frames made before the run that it may change.
    function C.sealed(fn, own)
        return C.W.sealed({
            own = own or {},
            allow = { H.env.GameTooltip },
            saved = M.saved(),
            hide = { "Hekili", { H.ns, "Apl" }, { H.ns, "L" } },
            watch = { ns = H.ns, addon = H.Hekili },
            depth = { ns = 1, addon = 1 },
        }, function()
            fn()
            C.drain()
        end)
    end

    return C
end

return M
