-- tests/Forever/helpers/stock_art.lua (1.3.0 lane LOOK-PAGES): the art pieces two client templates give a button and a text box, for the
-- UI harness, which knows neither (its vendored folder is never edited here). require it before the client is made; M.install( W ) lets a
-- button say its light.
local M = { TEMPLATES = require("vendor.wowui-harness.templates").TEMPLATES }
local TEMPLATES = M.TEMPLATES

local function art(key, ...)
    return { keys = { key }, kind = "Texture", points = { ... } }
end

-- Blizzard_SharedXML/SecureUIPanelTemplates.xml:39 (UIPanelButtonNoTooltipTemplate)
TEMPLATES.UIPanelButtonTemplate = {
    parts = {
        art("Left", { "TOPLEFT", nil, "TOPLEFT", 0, 0 }, { "BOTTOMLEFT", nil, "BOTTOMLEFT", 0, 0 }),
        art("Right", { "TOPRIGHT", nil, "TOPRIGHT", 0, 0 }, { "BOTTOMRIGHT", nil, "BOTTOMRIGHT", 0, 0 }),
        art("Middle", { "TOPLEFT", "Left", "TOPRIGHT", 0, 0 }, { "BOTTOMRIGHT", "Right", "BOTTOMLEFT", 0, 0 }),
        art("light", { "TOPLEFT", nil, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", nil, "BOTTOMRIGHT", 0, 0 }),
    },
}
-- Blizzard_SharedXML/Shared/InputBox/InputBoxTemplates.xml:43 (InputBoxVisualTemplate)
TEMPLATES.InputBoxTemplate = {
    parts = {
        art("Left", { "LEFT", nil, "LEFT", -5, 0 }),
        art("Right", { "RIGHT", nil, "RIGHT", 0, 0 }),
        art("Middle", { "LEFT", "Left", "RIGHT", 0, 0 }, { "RIGHT", "Right", "LEFT", 0, 0 }),
    },
}
for _, name in ipairs({ "UIPanelButtonTemplate", "InputBoxTemplate" }) do
    for i, part in ipairs(TEMPLATES[name].parts) do
        part.size = { (name == "InputBoxTemplate" and i < 3) and 8 or 12, name == "InputBoxTemplate" and 20 or 22 }
    end
end

-- The button's pictures and its states, as SecureUIPanelTemplates.lua:36-79 sets them (Up, Down, Disabled); .xml:47-69 has the pieces' coordinates.
local COORDS = {
    Left = { 0, 0.09375, 0, 0.6875 },
    Middle = { 0.09375, 0.53125, 0, 0.6875 },
    Right = { 0.53125, 0.625, 0, 0.6875 },
}
local function state(f, name)
    for key in pairs(COORDS) do
        f[key]:SetTexture("Interface\\Buttons\\UI-Panel-Button-" .. name)
    end
end
local SCRIPTS = {} -- one function for all of them, as the client's
for script, name in pairs({ OnMouseDown = "Down", OnMouseUp = "Up", OnShow = "Up" }) do
    SCRIPTS[script] = function(f)
        if not rawget(f, "__off") then
            state(f, name)
        end
    end
end
local function enable(f, on)
    rawset(f, "__off", not on or nil)
    state(f, on and "Up" or "Disabled")
end
local METHODS = {
    SetEnabled = enable,
    Enable = function(f)
        enable(f, true)
    end,
    Disable = function(f)
        enable(f, false)
    end,
    GetPushedTextOffset = function() -- the client's numbers are not known; the game shows them
        return 1, -1
    end,
}
local function dress(f)
    for key, c in pairs(COORDS) do
        f[key]:SetTexCoord(unpack(c))
        rawset(f[key], "__layer", "BACKGROUND")
    end
    rawset(f.light, "__layer", "HIGHLIGHT")
    state(f, "Up")
    for script, fn in pairs(SCRIPTS) do
        f:SetScript(script, fn)
    end
    for name, fn in pairs(METHODS) do
        rawset(f, name, fn)
    end
end
local templates = require("vendor.wowui-harness.templates")
local installed = templates.install
function templates.install(W, o)
    installed(W, o)
    local own = W.template
    function W.template(f, name)
        own(f, name)
        if name == "UIPanelButtonTemplate" and rawget(f, "Left") then
            dress(f)
        end
        return f
    end
end

function M.install(W)
    local own = W.host.create("Button").GetHighlightTexture
    W.set("GetHighlightTexture", function(f)
        return rawget(f, "light") or own and own(f)
    end)
end

return M
