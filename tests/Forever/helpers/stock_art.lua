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

function M.install(W)
    local own = W.host.create("Button").GetHighlightTexture
    W.set("GetHighlightTexture", function(f)
        return rawget(f, "light") or own and own(f)
    end)
end

return M
