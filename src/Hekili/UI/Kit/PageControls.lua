local _, ns = ...
-- UI/Kit/PageControls.lua (1.3.0 lane LOOK-PAGES, owner 12-24: "a throughline of consistent styling"): the buttons, key bindings and text
-- boxes of the options pages in the theme's boxes, and the kit's own button and the text box in its slider and check grid (Controls.lua).
-- Each is AceGUI's own widget, made by AceGUI's own constructor and dressed here, under a type of ours: a type has a pool of its own, so no
-- other addon ever gets a dressed one, and size, place, text, keys and behaviour stay AceGUI's. A widget without the parts we touch (another
-- client, a newer AceGUI from another addon) keeps the game's look.

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local type, pairs, ipairs = type, pairs, ipairs

--- The one table: the kind of an option -> its control on our pages. What is not in it (drop-downs, check boxes, colours) is AceGUI's.
K.PageControls = {
    execute = "HekiliPageButton",
    image = "HekiliKitTool", -- an execute whose image is a sign of the theme (Controls.lua); such an option names it itself
    input = "HekiliPageInput",
    multiline = "HekiliPageText",
    range = "HekiliPageSlider",
    keybinding = "HekiliPageKey",
}

local function give(group, inline)
    local lists = { group.args }
    for _, list in pairs(group.plugins or {}) do
        lists[#lists + 1] = list
    end
    for _, list in ipairs(lists) do
        for _, o in pairs(list) do
            if o.type == "group" then
                if inline or o.dialogInline or o.guiInline or o.inline then
                    give(o, true)
                end
            elseif not (o.dialogControl or o.control) and o.image == nil then
                o.dialogControl = K.PageControls[o.multiline and "multiline" or o.type]
            end
        end
    end
end

--- Before AceConfigDialog draws the group at `path` of `options` (its FeedGroup): each option in it, and in the inline groups on the same
--- page, that names no control of its own gets ours.
function K.GivePageControls(options, path)
    local group = options
    for _, key in ipairs(path) do
        local sub
        for _, list in pairs(group.plugins or {}) do
            sub = sub or list[key]
        end
        group = sub or group.args[key]
    end
    give(group)
end

-- the parts of `f` by these names, or nil when one is missing
local function parts(f, ...)
    local out = {}
    for i, key in ipairs({ ... }) do
        out[i] = type(f) == "table" and f[key]
        if not out[i] then
            return
        end
    end
    return out
end

-- the three pieces of a client button or text box see-through; false when `f` has not all of them
local function clear(f)
    local art = parts(f, "Left", "Middle", "Right")
    for _, t in ipairs(art or {}) do
        t:SetAlpha(0) -- not hidden: a button's template sets its pictures anew at each press
    end
    return art ~= nil
end

-- The theme's border round `f` of `w`, drawn again as `f` changes its size and as `w` is laid out (the client's scale may be another one);
-- color() says its colour. `left` more at that side, `high`: this high, in the middle of `f`. Returns the fill, to be coloured, and the
-- function that draws.
local function newBox(w, f, color, left, high)
    left = left or 0
    local border, fill = K.NewBorder(f), f:CreateTexture(nil, "BACKGROUND")
    K.FillBox(fill, f)
    if high then
        local i = K.Theme.border.inset
        fill:ClearAllPoints()
        fill:SetPoint("TOPLEFT", f, "LEFT", i - left, high / 2 - i)
        fill:SetPoint("BOTTOMRIGHT", f, "RIGHT", -i, i - high / 2)
    end
    local width, h = 0, 0
    local function draw()
        local wide, tall = f:GetSize()
        if wide > 0 and tall > 0 then -- else its widget stands nowhere, between two uses: the last size holds
            width, h = wide, tall
        elseif width == 0 then
            return
        end
        K.px = K.PixelSize(f) -- outside a layout of the kit: its last one may have been at another scale
        K.DrawBorder(border, width + left, high or h, color(), -left, high and (h - high) / 2 or 0)
    end
    f:HookScript("OnSizeChanged", draw)
    local own = w.SetWidth
    function w:SetWidth(to)
        own(self, to)
        draw()
    end
    return fill, draw
end

-- `w`:SetDisabled goes on to draw()
local function drawnOff(w, draw)
    local own = w.SetDisabled
    function w:SetDisabled(off)
        own(self, off)
        draw(off)
    end
end

-- A UIPanelButtonTemplate `b` of `w`: the boxed icon button's fill, light and edge. True when it has them.
local function dressButton(w, b)
    local light = b:GetHighlightTexture()
    if not (light and clear(b)) then
        return
    end
    local off = false
    local fill, draw = newBox(w, b, function()
        return off and K.Theme.look.off.edge or "line"
    end)
    local c = K.Color("box")
    fill:SetColorTexture(c[1], c[2], c[3], 1)
    light:SetColorTexture(1, 1, 1, 0.15)
    light:SetBlendMode("BLEND")
    K.FillBox(light, b)
    drawnOff(w, function(is)
        off = is
        draw()
    end)
    return true
end

-- A text box of `w`: its text in the edit box `e`, its box on `f`. The edge says as in our windows who has the keys, what was refused
-- (AceConfigDialog answers a text its option does not take with true) and what is off.
local function dressText(w, e, f, ...)
    local off, wrong, keys = false, false, false
    local fill, draw = newBox(w, f, function()
        return K.BorderColor(off, wrong, keys)
    end, ...)
    K.LayInside(fill, "text")
    e:HookScript("OnEditFocusGained", function()
        keys = true
        draw()
    end)
    e:HookScript("OnEditFocusLost", function()
        keys = false
        draw()
    end)
    drawnOff(w, function(is)
        off, wrong = is, false
        draw()
    end)
    local fire = w.Fire
    function w:Fire(name, ...)
        local refused = fire(self, name, ...)
        if name == "OnEnterPressed" or name == "OnTextChanged" then
            wrong = name == "OnEnterPressed" and refused == true
            draw()
        end
        return refused
    end
end

--- A large text box: AceGUI's MultiLineEditBox, or one built like it.
function K.DressLargeText(w)
    if parts(w, "scrollBG", "editBox") and w.scrollBG.SetBackdrop then
        w.scrollBG:SetBackdrop(nil)
        dressText(w, w.editBox, w.scrollBG)
    end
end

local function register(kind, stock, dress)
    local name = K.PageControls[kind] or kind
    AceGUI:RegisterWidgetType(name, function()
        local w = AceGUI.WidgetRegistry[stock]()
        w.type = name
        dress(w)
        return w
    end, 1)
end

register("execute", "Button", function(w)
    if dressButton(w, w.frame) then
        w.frame:SetNormalFontObject("GameFontHighlight") -- gold is the red one's
    end
end)

register("keybinding", "Keybinding", function(w)
    dressButton(w, w.button)
end)

register("input", "EditBox", function(w)
    if clear(w.editbox) then
        dressText(w, w.editbox, w.editbox, 5, 20) -- where the template has its own: 5 out at the left, 20 high
    end
end)

-- the kit's: as large as the widget, which has no label
register("HekiliKitBox", "EditBox", function(w)
    if clear(w.editbox) then
        dressText(w, w.editbox, w.frame)
    end
end)

register("range", "Slider", function(w)
    if parts(w.editbox, "SetBackdrop") then
        w.editbox:SetBackdrop(nil) -- its fill and its thin line, the one it lights under the pointer too
        dressText(w, w.editbox, w.editbox)
    end
end)

register("multiline", "MultiLineEditBox", K.DressLargeText)
