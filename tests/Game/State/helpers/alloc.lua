-- tests/Game/State/helpers/alloc.lua
-- Measures bytes allocated by a loop with the collector stopped (spec §2 zero-allocation rule).
-- Copied from Taco Dog Forever, tests/helpers/alloc.lua:7-33, its two measured calls put at one stack depth.
local M = {}

---@param fn fun(i: integer)
---@param iterations integer
---@return number bytes
function M.bytes(fn, iterations)
    local function loop(n)
        for i = 1, n do
            fn(i)
        end
    end
    collectgarbage("collect")
    collectgarbage("collect")
    collectgarbage("stop")
    -- The warm-up runs after the collection, through the measured path itself: any lazy one-time allocation happens
    -- first, and so does the regrowth of Lua's own buffers a full collection shrank (the stack): a cost per GC cycle,
    -- not per call, and a later iteration may need more of it than the first (L2233: 3648 bytes in a combined run).
    -- every local is declared first: both calls then run at one stack depth, so the first absorbs all of it
    local ok, err, before, after = true, nil, 0, 0
    ok, err = pcall(loop, 200)
    before = collectgarbage("count")
    if ok then
        ok, err = pcall(loop, iterations)
    end
    after = collectgarbage("count")
    collectgarbage("restart")
    if not ok then
        error(err, 0)
    end
    return (after - before) * 1024
end

return M
