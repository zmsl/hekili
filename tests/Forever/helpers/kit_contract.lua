-- tests/Forever/helpers/kit_contract.lua (APL editor plan, lane K0): one fresh headless client for a kit contract test
-- (design §8.1 V1-V4, V8). C.sealed(fn, own, watch) runs fn with the addon global, ns.Apl and ns.L absent, every TOC
-- saved variable, the namespace and the addon table (their own fields and those of each table in them) and the caller's
-- tables in `watch` compared, then drains the deferred work (C_Timer, OnUpdate) inside the same run, so a write put off
-- to the next frame is refused too (L2436 d); a timer still waiting after that fails the run. Text tokens come from a
-- resolver made here, never the addon's. A fresh client per test: every frame the run makes is its own (L2436 a).
local headless = require("Game.harness.headless")
local ww = require("Forever.helpers.warrior_world")
local input = require("vendor.wowui-harness.input")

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

--- A Slider's value as the client keeps it: inside its range, and OnValueChanged tells every change, a clamp by
--- SetMinMaxValues too (assumed: the client's Lua source does not show it). The harness has no slider of its own.
function M.sliders(W)
    local function set(self, v)
        v = math.max(rawget(self, "__lo") or 0, math.min(rawget(self, "__hi") or 0, v))
        if v ~= rawget(self, "__v") then
            rawset(self, "__v", v)
            input.Fire(self, "OnValueChanged", v)
        end
    end
    W.set("SetMinMaxValues", function(self, lo, hi)
        rawset(self, "__lo", lo)
        rawset(self, "__hi", hi)
        if rawget(self, "__v") then
            set(self, rawget(self, "__v"))
        end
    end)
    W.set("SetValue", set)
    W.set("GetValue", function(self)
        return rawget(self, "__v") or 0
    end)
end

local CACHE = { mw = true, mh = true, dirty = true, lm = true, lmText = true } -- layout caches, no state

--- What a player or caller can tell of a widget: its scalar fields, and each region's shown state, text and alpha.
function M.state(w)
    local out = {}
    for k, v in pairs(w) do
        if type(v) == "table" and type(v.GetObjectType) == "function" then
            out[k] = {
                shown = v:IsShown() and true or false,
                text = v.GetText and v:GetText() or nil,
                alpha = v.GetAlpha and v:GetAlpha(),
            }
        elseif type(v) ~= "table" and type(v) ~= "function" and not CACHE[k] then
            out[k] = v
        end
    end
    return out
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
    -- the client's answers the stub gives as constants: a frame's level and strata, and its children
    C.W.set("GetFrameLevel", function(f)
        return (select(2, input.DrawOrder(f)))
    end)
    C.W.set("GetFrameStrata", function(f)
        return (select(3, input.DrawOrder(f)))
    end)
    local function children(f)
        local out = {}
        for _, c in ipairs(C.W.host.frames) do
            if c:GetParent() == f and c:GetObjectType() ~= "Texture" and c:GetObjectType() ~= "FontString" then
                out[#out + 1] = c
            end
        end
        return out
    end
    C.W.set("GetNumChildren", function(f)
        return #children(f)
    end)
    C.W.set("GetChildren", function(f)
        return unpack(children(f))
    end)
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

    --- What the kit put off to a later frame: the timers and the OnUpdates of the frames made after the first `n0`
    --- (and of `own`), for a second. The core's own frames and timers stay out: they read the addon global.
    local function drain(n0, own)
        local frames, mine = C.W.host.frames, {}
        for i = n0 + 1, #frames do
            mine[frames[i]] = true
        end
        for _, f in ipairs(own or {}) do
            mine[f] = true
        end
        for _ = 1, 2 do
            for f in pairs(mine) do
                if not mine[f:GetParent()] then
                    C.W.tick(nil, f)
                end
            end
            H.RunTimers(H.env.GetTime() + 1)
        end
    end

    --- `fn` sealed; `own` the frames made before the run that it may change; `watch` ({ label = table }) the caller's
    --- own tables, the ones it hands the control: compared deeply.
    function C.sealed(fn, own, watch)
        local timers, n0 = H.timers, #C.W.host.frames
        local tables, depth = { ns = H.ns, addon = H.Hekili }, { ns = 1, addon = 1 }
        for _, root in ipairs({ "ns", "addon" }) do
            for k, v in next, tables[root] do
                if type(v) == "table" and v ~= C.K and rawget(v, "__stub") == nil then -- the kit counts in its own
                    local label = root .. "." .. tostring(k)
                    tables[label], depth[label] = v, 1
                end
            end
        end
        for label, t in pairs(watch or {}) do
            tables[label] = t
        end
        H.timers = {} -- the run's own only
        local ok, err = pcall(C.W.sealed, {
            own = own or {},
            allow = { H.env.GameTooltip },
            saved = M.saved(),
            hide = { "Hekili", { H.ns, "Apl" }, { H.ns, "L" } },
            watch = tables,
            depth = depth,
        }, function()
            fn()
            drain(n0, own)
        end)
        local late = nil
        for _, t in ipairs(H.timers) do
            if not t.cancelled then
                late = math.min(late or t.d, t.d)
            end
        end
        H.timers = timers
        if not ok then
            error(err, 0)
        end
        if late then
            error(("kit_contract: a timer of %s s was left over: what it writes nobody checked"):format(late), 0)
        end
    end

    --- V8: acquire, `use` (sets every option, runs every state), release, acquire: the pooled one equals the new one.
    function C.recycles(typeName, use)
        local w = C.AceGUI:Create(typeName)
        local fresh = M.state(w)
        use(w)
        C.AceGUI:Release(w)
        local again = C.AceGUI:Create(typeName)
        assert(again == w, "the pool hands the same widget out again")
        return fresh, M.state(again), again
    end

    return C
end

return M
