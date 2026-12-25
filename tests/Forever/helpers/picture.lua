-- tests/Forever/helpers/picture.lua (L2409 lane E1V): a kit window as a page a person can judge. Everything on it is what the
-- window's own regions say: fills, edges, shadows, texts with their colours, cut where the client cuts them. The client's own
-- art is drawn by hand and the legend under the picture says so: stock buttons, the few icons in GLYPHS, spell icons (a square).
-- With <dir>/fonts.lua (tools/kit_png.sh writes it from the player's own font files) texts have the game's letters and widths;
-- without it the harness's even 7 px a letter.
--   M.prepare( H, W, dir )    before the first widget: what the renderer reads is recorded from here on
--   M.html( G, root )         the page, and its height
local R = require("vendor.wowui-harness.render")

local M = {}
local rawget, rawset, floor, ceil, max, min = rawget, rawset, math.floor, math.ceil, math.max, math.min

M.LEGEND = "Drawn by hand, not the game's art: the red buttons, the arrows, signs and marks, the borders' art, the tooltip's frame, and the "
    .. "coloured squares that stand for spell icons. Boxes, lines, colours, places and texts are the window's own."

-- names the fixture lacks (it has the settings' alone), as spell_client_names.lua gives them
M.SPELLS = { [6673] = { enUS = "Battle Shout", deDE = "Schlachtruf", zhCN = "战斗怒吼" } }

-- the client's font objects the kit uses (Blizzard_Fonts): size, colour, file
local GOLD, WHITE = { 1, 0.82, 0 }, { 1, 1, 1 }
local FONTS = {
    GameFontNormal = { 12, GOLD, "FRIZQT" },
    GameFontNormalSmall = { 10, GOLD, "FRIZQT" },
    GameFontNormalLarge = { 16, GOLD, "FRIZQT" },
    GameFontHighlight = { 12, WHITE, "FRIZQT" },
    GameFontHighlightSmall = { 10, WHITE, "FRIZQT" },
    GameFontHighlightLarge = { 16, WHITE, "FRIZQT" },
    GameFontDisable = { 12, { 0.5, 0.5, 0.5 }, "FRIZQT" },
    ChatFontNormal = { 14, WHITE, "ARIALN" },
}

local LOGGED = {
    "SetTexture",
    "SetAtlas",
    "SetGradient",
    "SetFontObject",
    "SetFont",
    "SetMinMaxValues",
    "SetValue",
    "SetThumbTexture",
    "SetNonSpaceWrap",
    "SetJustifyV",
    "SetMultiLine",
    "SetVertexColor",
}

-- whether the client breaks a word that is longer than its line; else it cuts it there
local function breaks(PF, fs)
    local call = PF.LastCall(fs, "SetNonSpaceWrap")
    return call and call[1]
end

local function fontOf(PF, fs)
    local call = PF.LastCall(fs, "SetFontObject")
    return FONTS[call and call[1] or rawget(fs, "__fontObject")] or FONTS.GameFontHighlight
end

-- `t` in pieces: { text, color (nil: the string's own), icon = { size, file or atlas } }, codes taken out
local function pieces(H, t)
    local out, color, at = {}, nil, 1
    t = H.Plural(t)
    local function add(s)
        if s ~= "" then
            out[#out + 1] = { text = s, color = color }
        end
    end
    while at <= #t do
        local bar = t:find("|", at, true)
        if not bar then
            add(t:sub(at))
            break
        end
        add(t:sub(at, bar - 1))
        local rest = t:sub(bar)
        local code = rest:sub(2, 2)
        if code == "c" and rest:find("^|c%x%x%x%x%x%x%x%x") then
            color, at = "#" .. rest:sub(5, 10), bar + 10
        elseif code == "T" or code == "A" then
            local body = rest:match("^|[TA](.-)|[ta]")
            local file, size = body:match("^:?([^:]*):?(%d*)") -- |Tfile:16|t, |A:atlas:16:16|a
            out[#out + 1] = { icon = file, size = tonumber(size), atlas = code == "A" }
            at = bar + #body + 4
        elseif code == "H" then
            at = bar + #rest:match("^|H.-|h")
        elseif code == "|" then
            add("|")
            at = bar + 2
        else
            color = code ~= "r" and color or nil
            at = bar + 2
        end
    end
    return out
end

local CHAR = "[%z\1-\127\194-\244][\128-\191]*"
local function code(ch)
    local a, b, c = ch:byte(1, 3)
    return not b and a or not c and (a - 192) * 64 + b - 128 or (a - 224) * 4096 + (b - 128) * 64 + c - 128
end

-- the client's measure with the real letters: the methods the harness's text area has, over again
local function measureWith(H, W, faces)
    local function letters(fs, s)
        local size, _, face = unpack(fontOf(W.PF, fs))
        local w = 0
        for ch in s:gmatch(CHAR) do
            w = w + (faces[face][code(ch)] or (#ch > 2 and 1 or 0.55)) * size
        end
        return w
    end
    local function width(fs, t)
        local w = 0
        for _, p in ipairs(pieces(H, t)) do
            w = w + (p.icon and (p.size and p.size > 0 and p.size or fontOf(W.PF, fs)[1]) or letters(fs, p.text))
        end
        return w
    end
    local function lines(fs, at)
        local t = rawget(fs, "__text") or ""
        if t == "" then
            return 0, false
        end
        local whole = width(fs, t)
        if not at or whole <= at + 0.5 then
            return 1, false
        elseif not fs:CanWordWrap() then
            return 1, true
        end
        local n, x, cut = 1, 0, false
        for word in t:gsub("|T.-|t", "\1"):gmatch("%S+%s*") do
            local w = width(fs, (word:gsub("%s+$", ""):gsub("\1", "MM")))
            if x > 0 and x + w > at then
                n, x = n + 1, 0
            end
            if w > at and breaks(W.PF, fs) then
                n, w = n + ceil(w / at) - 1, 0
            end
            cut = cut or w > at
            x = x + width(fs, (word:gsub("\1", "MM")))
        end
        return n, cut
    end
    local function high(fs)
        return floor(fontOf(W.PF, fs)[1] * 1.17 + 0.5)
    end
    function W.measure(fs, at)
        local n, cut = lines(fs, at or rawget(fs, "__w"))
        return { width = width(fs, rawget(fs, "__text") or ""), height = n * high(fs), lines = n, truncated = cut }
    end
    local function wrap(fs)
        local pts = rawget(fs, "__points")
        return pts and #pts > 1 and W.textWidth(fs) or rawget(fs, "__w")
    end
    W.set("GetUnboundedStringWidth", function(fs)
        return W.measure(fs).width
    end)
    W.set("GetStringWidth", function(fs)
        local w, at = W.measure(fs).width, wrap(fs)
        return at and min(w, at) or w
    end)
    W.set("GetStringHeight", function(fs)
        return W.measure(fs, wrap(fs)).height
    end)
    W.set("GetNumLines", function(fs)
        return W.measure(fs, wrap(fs)).lines
    end)
    W.set("IsTruncated", function(fs)
        return W.measure(fs, wrap(fs)).truncated
    end)
end

function M.prepare(H, W, dir)
    for _, k in ipairs(LOGGED) do
        local own = rawget(W.methods, k)
        W.set(k, function(self, ...)
            local calls = rawget(self, "__calls") or {}
            rawset(self, "__calls", calls)
            calls[#calls + 1] = { method = k, ... }
            if own then
                return own(self, ...)
            end
        end)
    end
    W.set("SetAlpha", function(self, a)
        rawset(self, "__alpha", a)
        W.dirty()
    end)
    local string = rawget(W.methods, "CreateFontString")
    W.set("CreateFontString", function(self, name, layer, font)
        local fs = string(self, name, layer)
        rawset(fs, "__fontObject", font)
        return fs
    end)
    local template = W.template
    function W.template(f, name)
        rawset(f, "__from", name)
        return template(f, name)
    end
    local file = dir and io.open(dir .. "/fonts.lua")
    if file then
        file:close()
        M.fonts = true
        measureWith(H, W, dofile(dir .. "/fonts.lua"))
    end
end

-- Drawing ---------------------------------------------------------------------------------------------------------------------

local function svg(body, view)
    return '<svg viewBox="0 0 '
        .. (view or "16 16")
        .. '" width="100%" height="100%" fill="none" stroke="currentColor" '
        .. 'stroke-width="2" style="display:block">'
        .. body
        .. "</svg>"
end
local UP, DOWN = '<path d="M8 13V3M4 7l4-4 4 4"/>', '<path d="M8 3v10M4 9l4 4 4-4"/>'
local CROSS, TICK = '<path d="M4 4l8 8M12 4l-8 8"/>', '<path d="M3 8.5l3.5 3.5L13 4.5"/>'
local PLUS, MINUS = '<path d="M8 3v10M3 8h10"/>', '<path d="M3 8h10"/>'
local LENS = '<circle cx="7" cy="7" r="4"/><path d="M10 10l4 4"/>'
-- the client's pictures the kit uses, by hand: colour, drawing
local GLYPHS = {
    ["editmode-up-arrow"] = { "#e6e2d6", svg(UP) },
    ["editmode-down-arrow"] = { "#e6e2d6", svg(DOWN) },
    ["common-icon-backarrow"] = { "#ffd100", svg('<path d="M13 8H4M8 4L4 8l4 4"/>') },
    ["common-icon-forwardarrow"] = { "#ffd100", svg('<path d="M3 8h9M8 4l4 4-4 4"/>') },
    ["friends-icon-battlenet-copy"] = { "#e6e2d6", svg('<path d="M3 3h7v7H3zM6 6h7v7H6z"/>') },
    ["common-icon-redx"] = { "#ff6060", svg(CROSS) },
    ["common-icon-checkmark"] = { "#6fdc6f", svg(TICK) },
    ["common-icon-yellowx"] = { "#ffd100", svg(CROSS) },
    ["editmode-new-layout-plus"] = { "#6fdc6f", svg(PLUS) },
    ["Pencil-Icon"] = { "#ffd100", svg('<path d="M3 13l1-3 7-7 2 2-7 7z"/>') },
    ["UI-GuildButton-PublicNote-Up"] = { "#ffd100", svg('<path d="M4 2h8v12H4zM6 6h4M6 9h4"/>') },
    ["dropdown-hover-arrow"] = { "#a19d92", svg('<path d="M3 3l4 4 4-4"/>', "14 9") },
    ["common-search-magnifyingglass"] = { "#a19d92", svg(LENS) },
    ["common-search-clearbutton"] = { "#a19d92", svg(CROSS) },
    ["help-i"] = { "#71d5ff", svg('<circle cx="8" cy="8" r="6.5" stroke-width="1"/><path d="M8 7v5M8 4v1.6"/>') },
    ["UI-PlusButton-Up"] = { "#a19d92", svg('<path d="M6 4l4 4-4 4"/>') },
    ["UI-MinusButton-Up"] = { "#a19d92", svg('<path d="M4 6l4 4 4-4"/>') },
    ["UI-Dialog-Icon-AlertNew"] = { "#ffd100", svg('<path d="M8 2l6 12H2zM8 6v4M8 11.5v1"/>') },
    ["Indicator-Red"] = { "#ff6060", svg('<circle cx="8" cy="8" r="4" fill="currentColor"/>') },
    ["Indicator-Yellow"] = { "#ff9f40", svg('<circle cx="8" cy="8" r="4" fill="currentColor"/>') },
    ["Indicator-Gray"] = { "#a19d92", svg('<circle cx="8" cy="8" r="4" fill="currentColor"/>') },
    ["UI-RefreshButton"] = { "#ffd100", svg('<path d="M13 8a5 5 0 1 1-1.5-3.5M13 2v3h-3"/>') },
    ["communities-icon-searchmagnifyingglass"] = { "#ffd100", svg(LENS) },
    ["questlog-icon-setting"] = {
        "#e6e2d6",
        svg('<circle cx="8" cy="8" r="3"/><path d="M8 1v3M8 12v3M1 8h3M12 8h3"/>'),
    },
    minus = { "#a19d92", svg(MINUS) },
    ["130755"] = { "#8a8578", svg('<rect x="3" y="3" width="10" height="10" fill="#000" stroke-width="1"/>') }, -- a check box
    ["130751"] = { "#ffd100", svg(TICK) }, -- and its mark
    ["137057"] = { "#8a8578", svg('<path d="M1 15L15 1"/>') }, -- the tooltip's border: a line of a window's corner
}

local function short(file)
    return tostring(file):gsub("\\", "/"):match("([^/]+)$") or tostring(file)
end

-- a client picture: one drawn by hand, else a square in a colour of its own (a spell's icon)
local function picture(file, unknown)
    local g = GLYPHS[short(file)]
    if g then
        return "color:" .. g[1], g[2]
    elseif tonumber(file) then
        return ("background:hsl(%d,45%%,38%%);border:1px solid #000"):format(tonumber(file) * 47 % 360), ""
    end
    unknown[short(file)] = true
    return "outline:1px dashed #ff00c8", ""
end

local function css(c, alpha)
    return R.Rgba({ c[1] or 1, c[2] or 1, c[3] or 1, c[4] or 1 }, alpha)
end

local function family(font)
    return font[3] == "ARIALN" and "kitArial,'Arial Narrow',sans-serif" or "kitFriz,'Trebuchet MS',sans-serif"
end

-- the inside of a text: its colours, its icons
local function rich(H, text, font, unknown)
    local out = {}
    for _, p in ipairs(pieces(H, text)) do
        if p.icon then
            local size = p.size and p.size > 0 and p.size or font[1]
            local style, inner = picture(p.icon, unknown)
            out[#out + 1] = (
                '<span style="display:inline-block;box-sizing:border-box;width:%dpx;height:%dpx;'
                .. 'vertical-align:%s;%s">%s</span>'
            ):format(size, size, size > font[1] and "middle" or "-2px", style, inner)
        else
            out[#out + 1] = ('<span style="%s">%s</span>'):format(
                p.color and "color:" .. p.color or "",
                R.Escape(p.text)
            )
        end
    end
    return table.concat(out)
end

local JUSTIFY = { LEFT = "left", CENTER = "center", RIGHT = "right" }

local function textStyle(PF, object, font, alpha, lines, cut)
    local color = PF.TextColor(object) or font[2]
    local high = floor(font[1] * 1.17 + 0.5)
    return ("font:%dpx/%dpx %s;color:%s;text-align:%s;%s;text-shadow:1px 1px 0 #000"):format(
        font[1],
        high,
        family(font),
        css(color, alpha),
        JUSTIFY[PF.JustifyH(object) or "LEFT"] or "left",
        lines and "white-space:pre-wrap"
            or cut and "white-space:pre;overflow:hidden;text-overflow:ellipsis"
            or "white-space:pre"
    )
end

local STOCK = "background:linear-gradient(%s);border:1px solid %s;border-radius:3px;color:%s;font:12px/%dpx "
    .. "kitFriz,'Trebuchet MS',sans-serif;text-align:center;text-shadow:1px 1px 0 #000;white-space:nowrap;overflow:hidden"

-- the options window's metal border, from 3 to 11 in, and its plate behind the title (three textures of one file), after the owner's picture of the game
local FILL = "border:3px solid transparent;background:rgba(0,0,0,.6) padding-box"
local METAL = "border:3px solid transparent;box-shadow:inset 0 0 0 1px #2a2622,inset 0 0 0 4px #5b554e,inset 0 0 0 5px #221f1c,"
    .. "inset 0 0 0 7px #45403a,inset 0 0 0 8px #0a0908"
local PLATE = "#2a2622 2px 3px,#5b554e 3px 5px,#221f1c 5px 6px,#45403a 6px 7px,#0a0908 7px 25px,#45403a 25px 26px,#221f1c 26px 27px,"
    .. "#5b554e 27px 29px,#2a2622 29px 30px"

local function plate(from)
    local end_ = from == 0.21 and "left" or from == 0.67 and "right"
    local style = "background:linear-gradient(transparent 0 2px," .. PLATE .. ",transparent 30px)"
    if end_ then
        local at = end_ == "left" and "right" or "left"
        style = style .. ";clip-path:inset(2px " .. (at == "left" and "8px 10px 0" or "0 10px 8px") .. ")"
        return style,
            ('<div style="position:absolute;top:2px;height:28px;%s:8px;width:5px;background:#5b554e"></div>'):format(
                end_
            )
    end
    return style, ""
end

local function metal(bd)
    return bd and tostring(bd.edgeFile):find("DialogBox%-Border") ~= nil
end

local function frameArt(PF, o, r, alpha)
    local from, style, inner = rawget(o, "__from"), nil, ""
    local icon = rawget(o, "obj")
    if type(icon) == "table" and icon.plate and not icon.red then -- the kit's icon button is the client's only while it shows its plate
        return
    end
    local bd = PF.Backdrop(o)
    if metal(bd) then
        style = FILL
    elseif bd and not bd.edgeFile then
        style = "background:" .. css(bd.color, alpha)
    elseif bd then
        style = ("background:%s;border:1px solid %s;border-radius:4px"):format(
            css(bd.color or { 0, 0, 0 }, alpha),
            css(bd.borderColor or { 0.4, 0.4, 0.4 }, alpha)
        )
        local range, value = PF.LastCall(o, "SetMinMaxValues"), PF.LastCall(o, "SetValue")
        if PF.LastCall(o, "SetThumbTexture") and range and value then -- a slider's knob
            local x = (r.width - 10) * (value[1] - range[1]) / max(1, range[2] - range[1])
            inner = ('<div style="position:absolute;left:%dpx;top:-3px;width:10px;height:18px;background:#8a8578;'):format(
                x
            ) .. 'border:1px solid #000;border-radius:3px"></div>'
        end
    elseif from == "UIPanelButtonTemplate" then
        local w = rawget(o, "obj")
        local off = w and w.disabled
        style = STOCK:format(
            off and "#3a3a3a,#232323" or "#8e1a14,#5c0d09 55%,#470905",
            off and "#55534e" or "#a0702a",
            off and "#8a867c" or "#ffd100",
            r.height - 2
        )
        inner = R.Escape(R.Plain(w and w.text and rawget(w.text, "__text") or rawget(o, "__text") or ""))
    elseif from == "UIPanelCloseButton" then
        style = "background:linear-gradient(#8e1a14,#470905);border:1px solid #a0702a;border-radius:3px;color:#ffd100;"
            .. "padding:5px"
        inner = GLYPHS["common-search-clearbutton"][2]
    elseif from == "UIPanelScrollBarTemplate" then
        local range, value = PF.LastCall(o, "SetMinMaxValues"), PF.LastCall(o, "SetValue")
        local most = range and range[2] or 0
        local thumb = max(24, r.height * r.height / (r.height + most))
        local y = most > 0 and (r.height - thumb) * (value and value[1] or 0) / most or 0
        style = "background:rgba(0,0,0,.35)"
        inner = (
            '<div style="position:absolute;left:4px;width:8px;top:%dpx;height:%dpx;background:#6b665a;'
            .. 'border-radius:4px"></div>'
        ):format(y, thumb)
    end
    return style, inner
end

-- a piece of a box's border ( K.DrawBorder ), by the tile of the client's file it is: a line 1.5 in on its outer sides
local SIDES = {
    { "left" },
    { "right" },
    { "top" },
    { "bottom" },
    { "left", "top" },
    { "right", "top" },
    { "left", "bottom" },
    { "right", "bottom" },
}
local LIGHT = { left = 0.6, right = 0.63, top = 0.91, bottom = 0.63 } -- how light the file is there
local function tile(PF, o, alpha)
    local at, ink, line, near = PF.LastCall(o, "SetTexCoord"), PF.LastCall(o, "SetVertexColor"), {}, {}
    for _, side in ipairs(SIDES[floor(min(at[1], at[5]) * 8) + 1]) do
        local l = LIGHT[side]
        line[#line + 1] = ("border-%s:1px solid %s"):format(side, css({ ink[1] * l, ink[2] * l, ink[3] * l }, alpha))
        near[side] = 1.5
    end
    return "",
        ('<div style="position:absolute;inset:%gpx %gpx %gpx %gpx;%s%s"></div>'):format(
            near.top or 0,
            near.right or 0,
            near.bottom or 0,
            near.left or 0,
            table.concat(line, ";"),
            line[2]
                    and (";border-%s-%s-radius:3px"):format(
                        near.top and "top" or "bottom",
                        near.left and "left" or "right"
                    )
                or ""
        )
end

local function textureArt(PF, o, alpha, unknown)
    local calls, kind, call = rawget(o, "__calls") or {}, nil, nil
    for _, k in ipairs({ "SetColorTexture", "SetTexture", "SetAtlas" }) do
        local c, at = PF.LastCall(o, k)
        if c and (not call or at > call) then
            kind, call = k, at
        end
    end
    local c = call and calls[call]
    if not c or c[1] == nil or c[1] == "" then
        return nil
    elseif c[3] == "REPEAT" then -- Textures/Dots.tga down a line: two on, two off
        local ink, to = css(PF.LastCall(o, "SetVertexColor"), alpha), PF.LastCall(o, "SetTexCoord")[4]
        local dot = o:GetHeight() / to / 4
        return ("background:repeating-linear-gradient(%s 0 %gpx,transparent %gpx %gpx)"):format(ink, dot, dot, 2 * dot),
            ""
    elseif tostring(c[1]) == "131080" then
        return plate(PF.LastCall(o, "SetTexCoord")[1])
    elseif short(c[1]) == "UI-Tooltip-Border" then
        return tile(PF, o, alpha)
    elseif kind ~= "SetColorTexture" then
        local style, inner = picture(c[1], unknown)
        local ink = PF.LastCall(o, "SetVertexColor")
        if ink and ink[1] == 0 then -- a dark mark on a coloured block
            style = style .. ";color:#000"
        end
        style = style .. ";opacity:" .. alpha .. (PF.Desaturated(o) and ";filter:grayscale(1)" or "")
        return style, inner
    end
    local g = PF.LastCall(o, "SetGradient")
    if g then
        local a, b = g[2], g[3] -- from the bottom up, or from the left
        local function stop(x)
            return css({ x.r or x[1], x.g or x[2], x.b or x[3], x.a or x[4] }, alpha)
        end
        return ("background:linear-gradient(to %s,%s,%s)"):format(
            g[1] == "VERTICAL" and "top" or "right",
            stop(a),
            stop(b)
        ),
            ""
    end
    return "background:" .. css(c, alpha), ""
end

-- the game's tooltip as it is now, over its owner's right corner and inside the window's sides; "" with none open
local function tooltip(H, W, origin, unknown)
    local t = W.tooltip()
    if not (t.shown and t.owner and t.lines[1]) then
        return ""
    end
    local r, out = W.rect(t.owner), {}
    for i, l in ipairs(t.lines) do
        local font = FONTS[i == 1 and "GameFontHighlight" or "GameFontNormal"]
        local color = css(i == 1 and WHITE or GOLD, 1) -- as the kit gives them (Tooltip.lua): the title, our words
        out[i] = ('<div style="white-space:pre-wrap;font:%dpx/%dpx %s;color:%s">%s</div>'):format(
            i == 1 and 14 or 12,
            i == 1 and 18 or 15,
            family(font),
            color,
            rich(H, l, font, unknown)
        )
    end
    return (
        '<div style="position:absolute;z-index:9999;box-sizing:border-box;max-width:280px;right:%.1fpx;bottom:%.1fpx;'
        .. 'padding:9px 10px;background:rgba(9,9,20,.96);border:1px solid #9a9a9a;border-radius:4px">%s</div>'
    ):format(max(0, origin.right - r.right - 240), origin.bottom - r.top, table.concat(out))
end

--- `root` (a frame) and all that is on it. Raises for a client picture nobody has drawn yet.
function M.html(G, root)
    local W, H = G.W, G.H
    local PF, unknown = W.PF, {}
    local mine = {}
    for _, o in ipairs(H.frames) do
        local p = o
        while p and p ~= root do
            p = rawget(p, "__parent")
        end
        mine[#mine + 1] = p and o or nil
    end
    local scene = R.Solve({
        Frames = function()
            return mine
        end,
    }, PF, { root = H.env.UIParent, lookup = H.env })
    local origin, body = W.rect(root), {}
    local drawn, over = R.Draw(scene, { strict = true }), {}
    for i = 1, #drawn do -- that window's fill lies under the BACKGROUND of its frame, its metal over it
        local o = drawn[i].object
        if metal(PF.Backdrop(o)) then
            drawn[#drawn + 1] = { object = o, key = { [5] = R.LAYERS.BORDER }, metal = true }
        end
    end
    for i, entry in ipairs(drawn) do -- by level (helpers/mouse.lua), and what is at one level layer by layer, whatever frame it is of
        local f = entry.object
        while f and not f.GetFrameLevel or rawget(f, "__layer") do
            f = rawget(f, "__parent")
        end
        over[entry] = { f:GetFrameLevel(), entry.key[5], i }
    end
    table.sort(drawn, function(a, b)
        a, b = over[a], over[b]
        for i = 1, 3 do
            if a[i] ~= b[i] then
                return a[i] < b[i]
            end
        end
        return false
    end)
    for i, entry in ipairs(drawn) do
        local o = entry.object
        local kind, alpha = rawget(o, "__kind"), scene.alpha[o] or 1
        local ok, r = pcall(W.rect, o)
        local seen = ok and alpha > 0 and r.width > 0 and r.height > 0 and W.visibleRect(o)
        local style, inner
        if not seen or rawget(o, "__layer") == "HIGHLIGHT" then -- no pointer in a picture
            style = nil
        elseif kind == "FontString" then
            local text = rawget(o, "__text") or ""
            if text ~= "" then
                local font = fontOf(PF, o)
                local said = W.measure(o, r.width)
                local many = said.lines > 1
                style, inner = textStyle(PF, o, font, alpha, many, said.truncated), rich(H, text, font, unknown)
                local v = PF.LastCall(o, "SetJustifyV")
                if not many and not (v and v[1] == "TOP") then -- in the middle of its own box, as the client puts it
                    style = style .. (";line-height:%.1fpx"):format(r.height)
                end
                style = style
                    .. (breaks(PF, o) and ";overflow-wrap:anywhere" or "")
                    .. (many and ";overflow:hidden" or "")
            end
        elseif kind == "Texture" then
            style, inner = textureArt(PF, o, alpha, unknown)
        elseif kind == "EditBox" then
            local font = fontOf(PF, o)
            local multi = PF.LastCall(o, "SetMultiLine")
            style = textStyle(PF, o, font, alpha, multi and multi[1])
                .. (multi and multi[1] and "" or (";line-height:%dpx"):format(r.height))
                .. ";overflow:hidden"
            local inset = PF.LastCall(o, "SetTextInsets")
            if inset then
                style = style .. (";box-sizing:border-box;padding:0 %.2fpx 0 %.2fpx"):format(inset[2], inset[1])
            end
            inner = rich(H, rawget(o, "__text") or "", font, unknown)
        else
            style, inner = frameArt(PF, o, r, alpha)
            style = entry.metal and METAL or style
        end
        if style then
            local cut = ""
            if seen.width < r.width - 0.01 or seen.height < r.height - 0.01 then
                cut = (";clip-path:inset(%.2fpx %.2fpx %.2fpx %.2fpx)"):format(
                    seen.top - r.top,
                    r.right - seen.right,
                    r.bottom - seen.bottom,
                    seen.left - r.left
                )
            end
            body[#body + 1] = (
                '<div style="position:absolute;box-sizing:border-box;z-index:%d;left:%.2fpx;top:%.2fpx;'
                .. 'width:%.2fpx;height:%.2fpx;%s%s">%s</div>'
            ):format(i, r.left - origin.left, r.top - origin.top, r.width, r.height, style, cut, inner)
        end
    end
    body[#body + 1] = tooltip(H, W, origin, unknown)
    local names = {}
    for name in pairs(unknown) do
        names[#names + 1] = name
    end
    assert(not names[1], "a client picture the renderer has no drawing of: " .. table.concat(names, ", "))
    local over = type(rawget(root, "obj")) == "table" and rawget(root, "obj").titlebg and 12 or 0 -- the title plate stands out by that
    local high = origin.height + 34 + over
    return table.concat({
        '<!doctype html><meta charset="utf-8"><style>',
        "@font-face{font-family:kitFriz;src:url(FRIZQT.ttf)}@font-face{font-family:kitArial;src:url(ARIALN.ttf)}",
        "html,body{margin:0;background:#26282d}</style>",
        ('<div style="position:relative;margin-top:%dpx;clip-path:inset(-%dpx 0 0 0);width:%dpx;height:%dpx">'):format(
            over,
            over,
            origin.width,
            origin.height
        ),
        table.concat(body, "\n"),
        "</div>",
        ('<div style="font:10px/13px sans-serif;color:#c9c5ba;padding:4px 6px">%s</div>'):format(M.LEGEND),
    }, "\n"),
        origin.width,
        high
end

return M
