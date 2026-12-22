-- tests/Forever/helpers/layout_gallery.lua (lane H2): the kit's gallery booted headless for the layout specs: the
-- client's language and spell names, the pixel size, and the gallery driven through its own controls. The window is
-- made wide enough that the page, not the window, sets the width.
local headless = require("Game.harness.headless")
local fake = require("Game.State.helpers.fake_api")
local ww = require("Forever.helpers.warrior_world")
local NAMES = dofile("tests/Forever/fixtures/spell_client_names.lua")

local M = {}

M.LOCALES = { "enUS", "deDE", "esES", "frFR", "itIT", "zhCN" }

local function boot(locale, more)
    local new = fake.new
    fake.new = function(...)
        local api, ctl = new(...)
        local info = api.C_Spell.GetSpellInfo
        api.C_Spell.GetSpellInfo = function(id)
            local i = info(id)
            local names = NAMES[id] or more and more[id]
            if i and names then
                i.name = names[locale]
            end
            if i and more then
                i.iconID = id -- a picture tells the spells apart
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

--- o = { locale ("enUS"), px (1), width (640), long, advanced (true); for a picture: prepare = function(H, W), called before
--- the first widget, and spells, more names as the fixture has them }. Returns G = { H, K, W, AceGUI, page, window,
--- resize(width), settle() }.
function M.open(o)
    o = o or {}
    local H = boot(o.locale or "enUS", o.spells)
    H.FontMetrics(7, 14)
    local W = H.WowUI().use("scripts").use("keys").use("tooltip").use("templates")
    local measure = W.measure
    W.measure = function(fs, w) -- SetWordWrap(false) is one line, cut at its width; the harness sizes it as wrapped
        local t = measure(fs, w)
        if not fs:CanWordWrap() and t.lines > 1 then
            t.height, t.lines, t.truncated = t.height / t.lines, 1, true
        end
        return t
    end
    require("Forever.helpers.nonspace_wrap")(W)
    -- A new parent takes a frame's own level away, as the client does without SetFixedFrameLevel; the harness keeps it, so a
    -- pooled icon that was a search box's x lay under the row it was put in.
    local setParent = W.methods.SetParent
    W.set("SetParent", function(frame, parent)
        local values = rawget(frame, "__values")
        if values then
            values.level = nil
        end
        return setParent(frame, parent)
    end)
    if o.prepare then
        o.prepare(H, W)
    end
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

-- the four longest one-line labels the language has, at most 40 characters (memory settings-label-style)
local function longest(H)
    local list, seen = {}, {}
    for key, v in pairs(H.env.LibStub("AceLocale-3.0"):GetLocale("Hekili")) do
        v = v == true and key or v
        if type(v) == "string" and not v:find("[\n%%|{]") and not seen[v] then
            local chars = select(2, v:gsub("[^\128-\191]", ""))
            if chars <= 40 then
                seen[v] = chars
                list[#list + 1] = v
            end
        end
    end
    table.sort(list, function(a, b)
        if seen[a] ~= seen[b] then
            return seen[a] > seen[b]
        end
        return a < b
    end)
    return { list[1], list[2], list[3], list[4] }
end

-- a form as the editors will build one, its names in the client's language
function M.translated(G)
    local names = longest(G.H)
    local host = G.H.env.CreateFrame("Frame", nil, G.H.env.UIParent)
    host:SetPoint("TOPLEFT", G.H.env.UIParent, "TOPLEFT", 0, 0)
    host:SetSize(1400, 20000)
    host:Show()
    local page = G.AceGUI:Create("HekiliKitPage")
    page.frame:SetParent(host)
    page.frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
    page.frame:Show()
    local card = G.AceGUI:Create("HekiliKitCard")
    card:SetStyle({ columns = 1, gap = 0 })
    page:AddChild(card)
    local input = G.AceGUI:Create("HekiliKitInput")
    input:SetOptions({ label = names[1], value = "1", actions = { { text = "{ }", tip = "Edit" } } })
    card:AddChild(input)
    for i, t in ipairs({ "HekiliKitChoice", "HekiliKitSlider", "HekiliKitToggle" }) do
        local f = G.AceGUI:Create(t)
        f:SetLabel(names[i + 1])
        if t == "HekiliKitChoice" then
            f:SetList({ a = names[1] }, { "a" })
        elseif t == "HekiliKitSlider" then
            f:SetSliderValues(0, 10, 1)
        end
        f:SetForm(true)
        card:AddChild(f)
    end
    page:SetWidth(658)
    G.settle()
    return page, card, names
end

return M
