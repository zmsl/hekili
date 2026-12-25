local _, ns = ...
-- UI/Kit/PageControls.lua (1.3.0 lane LOOK-PAGES, owner 12-24: "a throughline of consistent styling"): the text boxes of the options
-- pages in the theme's boxes, and the text box in the kit's slider and check grid (Controls.lua); the pages' drop-downs, whose open
-- lists cut nothing (owner 12-25).
-- Each is AceGUI's own widget, made by AceGUI's own constructor and dressed here, under a type of ours: a type has a pool of its own, so no
-- other addon ever gets a dressed one, and size, place, text, keys and behaviour stay AceGUI's. A widget without the parts we touch (another
-- client, a newer AceGUI from another addon) keeps the game's look.

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local type, pairs, ipairs, max, ceil = type, pairs, ipairs, math.max, math.ceil

--- The one table: the kind of an option -> its control on our pages. What is not in it (buttons, key bindings, check boxes,
--- colours) is AceGUI's.
K.PageControls = {
    image = "HekiliKitTool", -- an execute whose image is a sign of the theme (Controls.lua); such an option names it itself
    input = "HekiliPageInput",
    multiline = "HekiliPageText",
    range = "HekiliPageSlider",
    select = "HekiliPageSelect",
    font = "HekiliPageFont", -- in place of LibSharedMedia's, which an option names itself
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
            elseif o.dialogControl == "LSM30_Font" then
                o.dialogControl = K.PageControls.font
            elseif not (o.dialogControl or o.control) and o.image == nil then
                o.dialogControl = K.PageControls[o.multiline and "multiline" or o.type]
            end
        end
    end
end

--- Before AceConfigDialog draws the group at `path` of `options` (its FeedGroup): each option in it, and in the inline groups on the same
--- page, that names no control of its own gets ours; a list of fonts too.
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

-- the three pieces of a client text box see-through; false when `f` has not all of them
local function clear(f)
    local art = parts(f, "Left", "Middle", "Right")
    for _, t in ipairs(art or {}) do
        t:SetAlpha(0)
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
    local disable = w.SetDisabled
    function w:SetDisabled(is)
        disable(self, is)
        off, wrong = is, false
        draw()
    end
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

local function wholeList(dd)
    dd:SetCallback("OnOpened", function()
        K.Parts.listOpened(dd.pullout, dd.frame)
    end)
    dd:SetCallback("OnClosed", function()
        K.Parts.listClosed(dd.pullout)
    end)
end

register("select", "Dropdown", function(w)
    local acquire = w.OnAcquire
    function w:OnAcquire()
        acquire(self)
        wholeList(self)
    end
end)

--- After AceConfigDialog has drawn a group in `container`: the drop-down it picks a sub-group with is AceConfigDialog's own choice of a
--- widget, and never goes back to a pool by itself, so its list is ours only until the release.
function K.DressGroups(container)
    for _, group in ipairs(container.children) do
        if group.type == "DropdownGroup" then
            local dd, release = group.dropdown, group.events.OnRelease
            wholeList(dd)
            group:SetCallback("OnRelease", function(...)
                dd:ClearFocus() -- an open list closes while it still tells us
                dd.events.OnOpened, dd.events.OnClosed = nil, nil
                if release then
                    release(...)
                end
            end)
        end
    end
end

-- the library places a list anew each time it hands one out
local FONT_CHROME, FONT_BAR = 50, 14 -- what a name has beside it (48) and 2 for the client's rounding, and the scroll bar's room
register("font", "LSM30_Font", function(w)
    local button = parts(w.frame, "dropButton")
    if not button then
        return
    end
    button[1]:HookScript("OnClick", function()
        local list = w.dropdown
        if not (list and parts(list, "contentRepo", "slider")) then
            return
        end
        local need = 0
        for _, line in ipairs(list.contentRepo) do
            need = max(need, line.text:GetUnboundedStringWidth())
        end
        need = ceil(need) + FONT_CHROME + (list.slider:IsShown() and FONT_BAR or 0)
        local width = w.frame:GetWidth()
        list:SetPoint("TOPRIGHT", w.frame, "BOTTOMRIGHT", max(need, width, 160) - width, 0) -- 160: the library's least
    end)
end)
