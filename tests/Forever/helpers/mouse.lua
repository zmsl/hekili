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
