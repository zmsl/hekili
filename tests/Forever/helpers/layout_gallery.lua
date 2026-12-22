-- tests/Forever/helpers/layout_gallery.lua (lane H2): the kit's gallery booted headless for the layout specs: the
-- client's language and spell names, the pixel size, and the gallery driven through its own controls. The window is
-- made wide enough that the page, not the window, sets the width.
local headless = require("Game.harness.headless")
local fake = require("Game.State.helpers.fake_api")
local ww = require("Forever.helpers.warrior_world")
local NAMES = dofile("tests/Forever/fixtures/spell_client_names.lua")

local M = {}

M.LOCALES = { "enUS", "deDE", "esES", "frFR", "itIT", "zhCN" }

local function boot(locale)
    local new = fake.new
    fake.new = function(...)
        local api, ctl = new(...)
        local info = api.C_Spell.GetSpellInfo
        api.C_Spell.GetSpellInfo = function(id)
            local i = info(id)
            if i and NAMES[id] then
                i.name = NAMES[id][locale]
            end
            return i
        end
        return api, ctl
    end
    local ok, H = pcall(headless.new, { character = ww.character(), pack = ww.PACK, locale = locale })
    fake.new = new
    assert(ok, H)
    assert(#H.loadErrors == 0, "the addon did not load")
    return H
end

--- o = { locale ("enUS"), px (1), width (640), long, advanced (true) }. Returns G = { H, K, W, AceGUI, page, window,
--- resize(width), settle() }.
function M.open(o)
    o = o or {}
    local H = boot(o.locale or "enUS")
    H.FontMetrics(7, 14)
    local W = H.WowUI().use("scripts").use("keys").use("tooltip").use("templates")
    local K = H.ns.UIKit
    local px = o.px or 1
    H.env.PixelUtil.GetPixelToUIUnitFactor = function()
        return px
    end
    H.Hekili.IsDev = true
    K.OpenGallery()
    local G = { H = H, K = K, W = W, AceGUI = H.env.LibStub("AceGUI-3.0") }
    G.page = K.GalleryPage()
    local scroll = G.page.parent
    G.window = scroll.parent
    local slider, long = G.window.children[1], G.window.children[3]

    --- Lays everything out and fails on a swallowed layout error (which would leave stale rects that pass).
    function G.settle()
        W.settle()
        assert(#H.errors == 0, H.errors[1])
        assert(K.px == px, "the pixel size did not take")
    end

    function G.resize(width)
        slider:Fire("OnValueChanged", width) -- the gallery's own page-width path
        G.settle()
    end

    G.window:SetWidth(1400)
    G.window:SetHeight(20000) -- the whole page in the scroll's view: a clipped part has no rect to check
    if o.long then
        long:SetValue(true)
        long:Fire("OnValueChanged", true)
    end
    if o.advanced == false then
        local toggle = G.page.children[1].children[2]
        toggle:Fire("OnValueChanged", false)
    end
    K.RelayoutAll()
    G.resize(o.width or 640)
    return G
end

return M
