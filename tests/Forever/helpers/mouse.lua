-- tests/Forever/helpers/mouse.lua (lane LIST-DRAG, L2507): the player's mouse as the client tells of it, for a drag.
-- As Blizzard's own UI relies on it (Forever source): a frame with RegisterForDrag( button ) gets OnDragStart when the button went
-- down on it and the pointer moved a few pixels; GetCursorPosition answers in screen pixels from the lower left, to be divided by
-- a frame's effective scale (InputUtil.lua:9); IsMouseButtonDown( button ) is true while it is held, wherever the pointer is
-- (ChatConfigFrame.lua:2482). Assumed, not proven: how many pixels, and that no click follows a drag.
--   local mouse = M.new( env, W )   env the client's globals, W its frames (wowui)
--   mouse.at( x, y )                the pointer, from the screen's top left, in UI units
--   mouse.press( frame, dx, dy )    the left button down on `frame`, at its middle or at (dx, dy) from its corner
--   mouse.up()                      let go: a click when it was no drag
--   mouse.held[ button ]            what is down; mouse.scale the frames' effective scale
local input = require("vendor.wowui-harness.input")

local M = {}
local FEW = 4

-- Which frame a click lands on -------------------------------------------------------------------------------------------
--   M.levels( W )             the client's rules for a frame's level and strata, before the first widget is made; the harness's own
--                             Topmost and ClickAt go by them too
--   M.hit( W, x, y )          the frame a click at (x, y) goes to, and another one that nothing decides between (a fault)
--   M.framed( W, host, cover ) what is wrong with the options window's own corner, edges and title, and with what lies under the dialog
--   M.missed( W, root )       every control under `root` whose own middle, where the player sees it, a click does not hit
-- The rules: CreateFrame and SetParent put a frame one level over its parent, SetFrameLevel where it says, and all in it moves
-- along; a new strata, its own or a new parent's, is that of all in it. (That is why the client has SetFixedFrameLevel and
-- SetFixedFrameStrata, to be left out of it. No Lua source shows the numbers: assumed.) Highest strata first, then level; what is
-- cut off by a scroll frame or SetClipsChildren takes no mouse. Two frames as high as each other: nothing says which one gets it.

-- made to take the mouse by the client itself, without EnableMouse
local TAKES = { Button = true, CheckButton = true, EditBox = true, Slider = true }
-- A frame given one of these takes the mouse, clicks too, also one with OnEnter alone: SetScript with it does EnableMouse( true ), and that is
-- motion and clicks (warcraft.wiki.gg, ScriptRegion:EnableMouse). Blizzard's code goes by it: the map reads IsMouseClickEnabled and
-- IsMouseMotionEnabled of a new pin before it gives it OnEnter, and sets both back after (Forever, Blizzard_MapCanvas.lua:292-317). EnableMouse
-- ( false ) after it takes both away. No frame of ours uses SetMouseClickEnabled or SetPropagateMouseClicks, so they are not known here.
local SCRIPTS = { OnMouseDown = 1, OnMouseUp = 1, OnClick = 1, OnDoubleClick = 1, OnEnter = 1, OnLeave = 1 }

local function level(f)
    local n = 0
    while f do
        n, f = n + (rawget(f, "__up") or 1), rawget(f, "__parent")
    end
    return n - 1 -- UIParent's is 0
end

local function strata(f)
    while f do
        local own = rawget(f, "__strata")
        if own then
            return own
        end
        f = rawget(f, "__parent")
    end
    return "MEDIUM"
end

local drawOrder, ruled = input.DrawOrder, setmetatable({}, { __mode = "k" }) -- the worlds with M.levels, by their UIParent
function input.DrawOrder(f)
    f = f and input.Target(f)
    local root = f
    while root and rawget(root, "__parent") do
        root = rawget(root, "__parent")
    end
    if not ruled[root or 0] then
        return drawOrder(f)
    end
    local s = strata(f)
    return input.STRATA_RANK[s] or 3, level(f), s
end

function M.levels(W)
    ruled[W.host.root] = true
    local own = setmetatable({}, { __mode = "k" }) -- the frames with a strata of their own
    local function forget(f)
        for g in pairs(own) do
            local up = g
            while up and up ~= f do
                up = rawget(up, "__parent")
            end
            if up then
                own[g] = nil
                rawset(g, "__strata", nil)
            end
        end
    end
    local function setLevel(f, l)
        local parent = rawget(f, "__parent")
        rawset(f, "__up", l - (parent and level(parent) or -1))
    end
    local function setStrata(f, s)
        forget(f)
        own[f] = true
        rawset(f, "__strata", s)
    end
    for _, f in ipairs(W.host.frames) do -- the addon's own, from when it loaded
        local v = rawget(f, "__values") or {}
        if v.level then
            setLevel(f, v.level)
        end
        if v.strata then
            setStrata(f, v.strata)
        end
    end
    for name, set in pairs({ SetFrameLevel = setLevel, SetFrameStrata = setStrata }) do
        local was = W.methods[name]
        W.set(name, function(f, value)
            set(f, value)
            return was(f, value)
        end)
    end
    local wheel = W.methods.EnableMouseWheel
    W.set("EnableMouseWheel", function(f, on)
        rawset(f, "__wheel", on and true or false)
        return wheel and wheel(f, on)
    end)
    local script = W.methods.SetScript
    W.set("SetScript", function(f, name, fn)
        if fn and SCRIPTS[name] then
            rawset(f, "__mouse", true)
        end
        return script(f, name, fn)
    end)
    local was = W.methods.SetParent
    W.set("SetParent", function(f, parent)
        if rawget(f, "__parent") ~= parent then
            forget(f)
            rawset(f, "__up", 1)
        end
        return was(f, parent)
    end)
    local function children(f)
        local out = {}
        for _, c in ipairs(W.host.frames) do
            local kind = rawget(c, "__kind") or rawget(c, "__stub")
            if rawget(c, "__parent") == f and kind ~= "Texture" and kind ~= "FontString" then
                out[#out + 1] = c
            end
        end
        return out
    end
    W.set("GetNumChildren", function(f)
        return #children(f)
    end)
    W.set("GetChildren", function(f)
        return unpack(children(f))
    end)
    W.set("GetFrameLevel", level)
    W.set("GetFrameStrata", strata)
end

function M.takes(f)
    local on = rawget(f, "__mouse")
    if on ~= nil then
        return on
    elseif TAKES[rawget(f, "__kind") or rawget(f, "__stub")] then
        return true
    end
    for name in pairs(rawget(f, "__scripts") or {}) do
        if SCRIPTS[name] then
            return true
        end
    end
    return false
end

-- where the player sees `f`: left, top, right, bottom; nil: nowhere
local function seen(W, f)
    if not f:IsVisible() then
        return
    end
    local r = W.solved(f)
    if r.failed or not (r.widthKnown and r.heightKnown) then
        return
    end
    local l, t, rt, b = r.left, r.top, r.left + r.width, r.top + r.height
    local child, up = f, rawget(f, "__parent")
    while up do
        if rawget(up, "__clips") or rawget(up, "__scrollChild") == child then
            local c = W.solved(up)
            l, t = math.max(l, c.left), math.max(t, c.top)
            rt, b = math.min(rt, c.left + c.width), math.min(b, c.top + c.height)
        end
        child, up = up, rawget(up, "__parent")
    end
    if rt - l >= 1 and b - t >= 1 then
        return l, t, rt, b
    end
end

-- all that takes the mouse now ( `takes`: or the wheel ), with its place
local function targets(W, takes)
    local out = {}
    for _, f in ipairs(W.host.frames) do
        local kind = rawget(f, "__kind") or rawget(f, "__stub")
        if kind ~= "Texture" and kind ~= "FontString" and (takes or M.takes)(f) then
            local l, t, r, b = seen(W, f)
            if l then
                local rank, high = input.DrawOrder(f)
                out[#out + 1] = { f = f, l = l, t = t, r = r, b = b, z = rank * 1e6 + high }
            end
        end
    end
    return out
end

local function top(all, x, y)
    local best, tie
    for _, o in ipairs(all) do
        if x >= o.l and x < o.r and y >= o.t and y < o.b then
            if not best or o.z > best.z then
                best, tie = o, nil
            elseif o.z == best.z then
                tie = o
            end
        end
    end
    return best and best.f, tie and tie.f
end

function M.hit(W, x, y)
    return top(targets(W), x, y)
end

local function under(f, root)
    while f and f ~= root do
        f = rawget(f, "__parent")
    end
    return f ~= nil
end

-- a control in words: the kit's or AceGUI's widget it is of, its own text if any, and what sort of frame
local function say(f)
    if not f then
        return "nothing"
    end
    local up = f
    while up and type(rawget(up, "obj")) ~= "table" do
        up = rawget(up, "__parent")
    end
    local w = up and rawget(up, "obj")
    local said = w and (rawget(w, "rawTitle") or rawget(w, "rawLabel") or rawget(w, "label"))
    return ("%s%s %s, level %s %d"):format(
        w and w.type or "?",
        type(said) == "string" and " '" .. said .. "'" or "",
        rawget(f, "__kind") or rawget(f, "__stub"),
        strata(f),
        level(f)
    )
end

-- The wheel is asked for on its own: a frame that takes clicks and not the wheel lets it through to what lies under it (Blizzard's
-- DropdownButton.lua:82 turns it off so that the list it stands in scrolls). SetScript("OnMouseWheel") turns it on.
local function wheels(f)
    local on = rawget(f, "__wheel")
    if on == nil then
        on = (rawget(f, "__scripts") or {}).OnMouseWheel ~= nil
    end
    return on
end

--- The controls under `root`, each { f, what = in words, wheel = the frame that gets the wheel over its middle, or nil }.
function M.turned(W, root)
    local wheel, out = targets(W, wheels), {}
    for _, o in ipairs(targets(W)) do
        if under(o.f, root) then
            out[#out + 1] = { f = o.f, what = say(o.f), wheel = top(wheel, (o.l + o.r) / 2, (o.t + o.b) / 2) }
        end
    end
    return out
end

--- `n`, how many controls were asked, and what is wrong with them, or with a frame that takes the mouse for its tooltip alone. A row of a list, or a scroll frame, may have its own controls on its middle, and
--- two buttons with one handler (a stock drop-down's) are one.
function M.missed(W, root)
    local all, out, n = targets(W), {}, 0
    for _, o in ipairs(all) do
        local f, scripts = o.f, rawget(o.f, "__scripts") or {}
        local kind = rawget(f, "__kind") or rawget(f, "__stub")
        local acts = scripts.OnClick or scripts.OnMouseUp or kind == "EditBox" or kind == "Slider" -- OnMouseUp: AceGUI's check box
        if under(f, root) then
            n = n + (acts and 1 or 0)
            local x, y = (o.l + o.r) / 2, (o.t + o.b) / 2
            local got, tie = top(all, x, y)
            local its = rawget(got, "__scripts") or {}
            local fine = got == f
                or scripts.OnClick and its.OnClick == scripts.OnClick
                or (rawget(f, "row") and rawget(f, "cells") or rawget(f, "__scrollChild")) and under(got, f)
            if tie or acts and not fine then
                out[#out + 1] = ("%s at %d, %d: %s %s"):format(
                    say(f),
                    x,
                    y,
                    tie and "nothing decides between " .. say(got) .. " and" or "a click hits",
                    say(tie or got)
                )
            end
        end
    end
    return n, out
end

--- What is wrong with the options window `host` (AceGUI's Frame) under a filled dialog: a place on its corner, edges or title that is not
--- its own any more, or one inside where a click reaches the window or a control under the dialog. `cover`: the dialog's frame, or that of
--- the one over it.
function M.framed(W, host, cover)
    local all, out, r = targets(W), {}, W.rect(host.frame)
    local parts = {
        { "corner", host.sizer_se, r.right - 3, r.bottom - 3 },
        { "corner's lines", host.sizer_se, r.right - 12, r.bottom - 12 },
        { "corner's end", host.sizer_se, r.right - 24, r.bottom - 24 },
        { "right edge", host.sizer_e, r.right - 4, (r.top + r.bottom) / 2 },
        { "right edge, over the dialog", host.sizer_e, r.right - 12, (r.top + r.bottom) / 2 },
        { "lower edge", host.sizer_s, (r.left + r.right) / 2, r.bottom - 4 },
        { "lower edge, over the dialog", host.sizer_s, (r.left + r.right) / 2, r.bottom - 12 },
        { "title", host.titletext:GetParent(), (r.left + r.right) / 2, r.top + 10 },
    }
    local own = { [host.frame] = true }
    for _, p in ipairs(parts) do
        own[p[2]] = true
        local got, tie = top(all, p[3], p[4])
        if got ~= p[2] or tie then
            out[#out + 1] = ("the window's %s: a click hits %s"):format(p[1], say(tie or got))
        end
    end
    for x = r.left + 10, r.right - 10, 7 do
        for y = r.top + 29, r.bottom - 10, 7 do
            local got = top(all, x, y)
            local edge = got ~= host.frame and own[got] and (x > r.right - 26 or y > r.bottom - 26)
            if not edge and not under(got, cover) then
                out[#out + 1] = ("under the dialog, %d from the left and %d from the top: %s"):format(
                    x - r.left,
                    y - r.top,
                    say(got)
                )
                return out
            end
        end
    end
    return out
end

function M.new(env, W)
    local m = { x = 0, y = 0, scale = 1, held = {} }
    env.GetCursorPosition = function()
        return m.x * m.scale, (env.UIParent:GetHeight() - m.y) * m.scale
    end
    env.IsMouseButtonDown = function(button)
        return m.held[button] == true
    end
    W.set("IsMouseOver", function(f)
        local r = f:IsVisible() and W.rect(f)
        return r and m.x >= r.left and m.x <= r.left + r.width and m.y >= r.top and m.y <= r.top + r.height or false
    end)
    W.set("GetEffectiveScale", function()
        return m.scale
    end)
    W.set("RegisterForDrag", function(f, button)
        rawset(f, "__drags", button)
    end)

    --- One frame of the game: `dt` seconds, for the frames under `m.root` (nil: all).
    function m.frame(dt)
        W.tick(dt or 1 / 60, m.root)
    end
    function m.at(x, y)
        m.x, m.y = x, y
        local f = m.down
        if f and not m.dragged and math.max(math.abs(x - m.x0), math.abs(y - m.y0)) > FEW then
            m.dragged = true
            if rawget(f, "__drags") == "LeftButton" then
                input.Fire(f, "OnDragStart", "LeftButton")
            end
        end
        m.frame()
    end
    function m.press(frame, dx, dy)
        local r = W.rect(frame)
        assert(frame:IsVisible(), "nobody can see it")
        m.x, m.y = r.left + (dx or r.width / 2), r.top + (dy or r.height / 2)
        m.down, m.dragged, m.x0, m.y0, m.held.LeftButton = frame, false, m.x, m.y, true
    end
    function m.up()
        local f, dragged = m.down, m.dragged
        m.down, m.held.LeftButton = nil, nil
        if f and not dragged then
            input.Click(f)
        end
        m.frame()
    end
    return m
end

return M
