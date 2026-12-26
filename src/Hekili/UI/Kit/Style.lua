local _, ns = ...
-- UI/Kit/Style.lua (UI kit core, lane B): the kit's one theme table of tokens, the style merge and the style
-- validator. Pure Lua, no frames: busted loads it alone. Each kit control has a default style from its type; an owner
-- overrides only what it needs (no cascade). The validator rejects an unknown key, a key not built yet, an unknown
-- token and a wrong value type, so a typo is an error instead of a silent no-op (review 2.3).

local K = ns.UIKit or {}
ns.UIKit = K

local type, pairs, floor, format = type, pairs, math.floor, string.format

-- Colours from the approved settings mock (settings-designs.html, the game's dark look).
K.Theme = {
    space = { xs = 2, s = 4, m = 8, l = 12, xl = 16, column = 32 }, -- column: between a grid's columns (owner 11-30)
    -- a form's fixed sizes in UI units (owner 12b), not spacing tokens: a row is a control and the issue slot kept
    -- under it, a card's header bar, and the form grid's columns (label, field, icon action); a list's row and the
    -- step each depth of it is set in
    size = { control = 32, issue = 16, header = 34, label = 230, field = 300, action = 28, row = 24, indent = 22 },
    -- the options window (AceGUI's Frame) as a filled dialog takes its inside: the metal of its border (UI-DialogBox-Border at 32) ends
    -- 11.4 in at the sides and 10.3 up at the foot, its title plate 25 down; its content stands 17 in, a dialog's head 36 down;
    -- its Close is the last button, 27 from the right and 17 up; its own fill begins `under` in, under the metal
    window = { under = 8, border = 12, foot = 11, title = 27, content = 17, head = 36, button = 27 },
    -- the one icon button of the addon, the client's red one (owner 12-25): its box, the sign in it, and the
    -- space between two of them; then the signs by what they do, each light enough for the red (12-25: a red X is lost on it): an atlas,
    -- a size where the picture needs another
    tool = { box = 24, sign = 14, gap = "xs" },
    signs = {
        up = { icon = "editmode-up-arrow" },
        down = { icon = "editmode-down-arrow" },
        add = { icon = "editmode-new-layout-plus", size = 12 },
        delete = { icon = "common-icon-yellowx" },
        -- it comes in a small frame of its own: cropped, the box has the one border
        edit = { icon = "Pencil-Icon", crop = 1 / 6, texture = "Interface\\Buttons\\UI-GuildButton-PublicNote-Up" }, -- a client without it: a note
        copy = { icon = "friends-icon-battlenet-copy" },
        reload = { icon = "UI-RefreshButton", size = 16 },
        open = { icon = "communities-icon-searchmagnifyingglass" },
        menu = { icon = "questlog-icon-setting", size = 16 },
    },
    -- the one border of every box: buttons, fields, rows, the pill (owner 12-24: soft, with light and shade, no thin line of one colour).
    -- The client's own art in eight pieces, as the cards have it. `size`: a corner's side on the box; `plain`: its tint without a state;
    -- `quiet`: how much of that is left when it is off or only to read. A box's fill begins `inset` in, under the line.
    border = { file = "Interface\\Tooltips\\UI-Tooltip-Border", size = 10, plain = 0.4, quiet = 0.5, inset = 2 },
    -- the inside of a box: black laid over whatever ground it stands on, never a colour of its own (owner 12-24: "I hate those dark
    -- text boxes"): how much of it for a text box, and for a quiet drop-down (K.LayInside)
    inside = { text = 0.5, quiet = 0.35 },
    -- a group's name in a list, an open drop-down's or the search window's (owner 12-25): in `ink`, the entries `step` behind it. `look` is
    -- the one word for all of them: "band", a soft band behind the name; "line", a line after it; "plain", the name alone. Band and
    -- line fade out to the right and have `room` over them.
    heading = {
        look = "band",
        ink = "gold",
        step = 9,
        band = { alpha = 0.22, out = 4, room = "s" }, -- out: it begins that far before the name
        line = { alpha = 0.6, high = 1, gap = "m", room = "s" },
        plain = {},
    },
    color = {
        gold = { 1, 0.82, 0 }, -- #ffd100
        text = { 0.902, 0.886, 0.839 }, -- #e6e2d6
        dim = { 0.631, 0.616, 0.573 }, -- #a19d92
        lit = { 1, 1, 1 }, -- a button's words under the pointer (the client's GameFontHighlight)
        grey = { 0.5, 0.5, 0.5 }, -- and off (GameFontDisable)
        line = { 0.227, 0.231, 0.267 }, -- #3a3b44
        unknown = { 0.36, 0.365, 0.4 }, -- #5c5d66 (a value nobody knows: a block between good and bad)
        box = { 0.114, 0.118, 0.141 }, -- #1d1e24
        bg = { 0.082, 0.082, 0.082 }, -- #151515 (what a dialog's parts stand on: the options window's own, without the game through it)
        card = { 0.091, 0.091, 0.091 }, -- #171717 (what a card's inside comes to on `bg`: `backdrop.panel` over it)
        band = { 0.043, 0.047, 0.059 }, -- #0b0c0f (the spec header's fill: darker than the cards under it)
        advanced = { 1, 0.624, 0.251 }, -- #ff9f40
        link = { 0.443, 0.835, 1 }, -- #71d5ff
        good = { 0.435, 0.863, 0.435 }, -- #6fdc6f (a status pill: all is well)
        bad = { 1, 0.376, 0.376 }, -- #ff6060 (an error: an issue line, a banner)
    },
    -- how a thing looks while the pointer is on it, while it is the picked one, while it is off, and while it has the
    -- player's keys (a text box): colour tokens
    look = {
        hover = { fill = "text", alpha = 0.08 },
        picked = { fill = "line", ink = "gold" },
        off = { ink = "dim", edge = "quiet", alpha = 0.5 },
        keyboard = { edge = "link" },
        readOnly = { alpha = 0 }, -- a text box nobody types in: its fill's alpha; its edge is that of one that is off
    },
    -- A box's edge as the options window's own panes draw it (owner 11-30: the bevelled inner shadow): AceGUI's
    -- InlineGroup / TreeGroup backdrop, its colours, and `inset`, the widest of its insets (a box's padding is never
    -- less, so content never sits on the bevel).
    backdrop = {
        panel = {
            backdrop = {
                bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true,
                tileSize = 16,
                edgeSize = 16,
                insets = { left = 3, right = 3, top = 5, bottom = 3 },
            },
            color = { 0.1, 0.1, 0.1, 0.5 },
            border = { 0.4, 0.4, 0.4, 1 },
            inset = 5,
        },
    },
}

--- A spacing value in UI units: a token name or a number (nil: 0).
function K.Space(v)
    if type(v) == "number" then
        return v
    end
    return v and K.Theme.space[v] or 0
end

--- A colour token's { r, g, b } (nil for an unknown token).
function K.Color(token)
    return K.Theme.color[token]
end

--- A colour token as a text colour code, "|cffrrggbb" (nil for no or an unknown token).
function K.ColorCode(token)
    local c = token and K.Theme.color[token]
    return c and format("|cff%02x%02x%02x", floor(c[1] * 255 + 0.5), floor(c[2] * 255 + 0.5), floor(c[3] * 255 + 0.5))
end

-- The CSS vocabulary the kit documents but has not built (review 2.4): named, so the error says so.
local NOT_BUILT = { alignSelf = true, width = true, height = true, minWidth = true }

local function isSpace(v)
    return (type(v) == "number" and v >= 0) or (type(v) == "string" and K.Theme.space[v] ~= nil)
end

local function isSize(v)
    return (type(v) == "number" and v >= 0) or (type(v) == "string" and K.Theme.size[v] ~= nil)
end

local function spaceError(key, v)
    if type(v) == "string" then
        return format("unknown spacing token '%s' in %s", v, key)
    end
    return format("%s must be a spacing token or a number >= 0", key)
end

local function oneOf(...)
    local set, names = {}, table.concat({ ... }, ", ")
    for i = 1, select("#", ...) do
        set[select(i, ...)] = true
    end
    return function(key, v)
        if not set[v] then
            return format("%s must be one of %s, not %s", key, names, tostring(v))
        end
    end
end

-- True when table `t` holds no key besides `...` (a misspelt sub-key is an error, not a silent no-op).
local function onlyKeys(t, ...)
    local ok = {}
    for i = 1, select("#", ...) do
        ok[select(i, ...)] = true
    end
    for k in pairs(t) do
        if not ok[k] then
            return false
        end
    end
    return true
end

-- True for a list of columns as K.Columns takes it (Solver.lua): a size, "fill", or { width = one of these, min = size }.
local function columnList(v)
    for i, c in pairs(v) do
        local col = type(c) == "table" and c or { width = c }
        if type(i) ~= "number" or not onlyKeys(col, "width", "min") or not isSize(col.min or 0) then
            return false
        elseif col.width ~= "fill" and not isSize(col.width) then
            return false
        end
    end
    return v[1] ~= nil
end

-- One check per built key: nil when the value is good, else the message.
local CHECK = {
    layout = oneOf("stack", "grid"),
    direction = oneOf("row", "column"),
    align = oneOf("start", "center", "end", "stretch"),
    justify = oneOf("start", "center", "end", "between"),
    wrap = function(key, v)
        if type(v) ~= "boolean" then
            return key .. " must be true or false"
        end
    end,
    gap = function(key, v)
        if type(v) == "table" then
            if not onlyKeys(v, "row", "column") then
                return key .. " must be { row = space, column = space }"
            end
            if not (isSpace(v.row or 0) and isSpace(v.column or 0)) then
                return key .. " must be { row = space, column = space }"
            end
        elseif not isSpace(v) then
            return spaceError(key, v)
        end
    end,
    columns = function(key, v)
        local ok
        if type(v) == "table" then
            ok = columnList(v) or onlyKeys(v, "minWidth") and type(v.minWidth) == "number" and v.minWidth > 0
        else
            ok = type(v) == "number" and v >= 1 and v == floor(v)
        end
        if not ok then
            return key .. " must be a whole number >= 1, { minWidth = n > 0 } or a list of columns"
        end
    end,
    span = function(key, v)
        if v ~= "full" and not (type(v) == "number" and v >= 1 and v == floor(v)) then
            return key .. ' must be a whole number >= 1 or "full"'
        end
    end,
    grow = function(key, v)
        if not (type(v) == "number" and v >= 0) then
            return key .. " must be a number >= 0"
        end
    end,
    border = function(key, v)
        if v == false then
            return
        end
        if type(v) ~= "table" or not onlyKeys(v, "size", "color") or not (type(v.size) == "number" and v.size >= 0) then
            return key .. " must be false or { size = n >= 0, color = token }"
        end
        if not K.Theme.color[v.color] then
            return format("unknown colour token '%s' in %s", tostring(v.color), key)
        end
    end,
    background = function(key, v)
        if v ~= false and not K.Theme.color[v] then
            return format("unknown colour token '%s' in %s", tostring(v), key)
        end
    end,
    backdrop = function(key, v)
        if v ~= false and not K.Theme.backdrop[v] then
            return format("unknown backdrop token '%s' in %s", tostring(v), key)
        end
    end,
    maxWidth = function(key, v)
        if not (type(v) == "number" and v > 0) then
            return key .. " must be a number > 0"
        end
    end,
}
local function edges(key, v)
    if type(v) == "table" then
        if #v ~= 4 then
            return key .. " must be a spacing value or { top, right, bottom, left }"
        end
        for i = 1, 4 do
            if not isSpace(v[i]) then
                return spaceError(key, v[i])
            end
        end
    elseif not isSpace(v) then
        return spaceError(key, v)
    end
end
CHECK.padding, CHECK.margin = edges, edges

--- true, or false and the first problem.
function K.ValidateStyle(style)
    if style == nil then
        return true
    end
    if type(style) ~= "table" then
        return false, "a style must be a table, not " .. type(style)
    end
    for key, v in pairs(style) do
        if NOT_BUILT[key] then
            return false, format("style key '%s' is not built yet", tostring(key))
        end
        local check = CHECK[key]
        if not check then
            return false, format("unknown style key '%s'", tostring(key))
        end
        local err = check(key, v)
        if err then
            return false, err
        end
    end
    return true
end

--- A new style: `defaults`' keys, then `override`'s (validated; raises on a bad one). Neither input is written.
function K.MergeStyle(defaults, override)
    local ok, err = K.ValidateStyle(override)
    if not ok then
        error("UI kit style: " .. err, 2)
    end
    local s = {}
    for k, v in pairs(defaults or {}) do
        s[k] = v
    end
    for k, v in pairs(override or {}) do
        s[k] = v
    end
    return s
end

--- { top, right, bottom, left } in UI units from a padding or margin value (`out` reused when given).
function K.Edges(v, out)
    out = out or {}
    if type(v) == "table" then
        out[1], out[2], out[3], out[4] = K.Space(v[1]), K.Space(v[2]), K.Space(v[3]), K.Space(v[4])
    else
        local n = K.Space(v)
        out[1], out[2], out[3], out[4] = n, n, n, n
    end
    return out
end
