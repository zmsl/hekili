-- tests/Game/State/helpers/alloc.lua
-- Measures bytes allocated by a loop with the collector stopped (spec §2 zero-allocation rule).
-- Copied from Taco Dog Forever, tests/helpers/alloc.lua:7-33, its two measured calls put at one stack depth.
local M = {}

-- A plain Lua recursion n deep: it grows the Lua stack (and PUC's call-info array) to hold n of its frames.
local function deep(n)
    if n > 0 then
        return 1 + deep(n - 1)
    end
    return 0
end

---@param fn fun(i: integer)
---@param iterations integer
---@return number bytes
function M.bytes(fn, iterations)
    for i = 1, 200 do -- warm-up: let any lazy one-time allocation happen first
        fn(i)
    end
    local function loop(n)
        for i = 1, n do
            fn(i)
        end
    end
    collectgarbage("collect")
    collectgarbage("collect")
    collectgarbage("stop")
    -- A full collection shrinks Lua's own buffers (e.g. the stack), and the first call through the same path
    -- regrows them once: a cost per GC cycle, not per call. Absorb it through the measured path itself; and grow the
    -- stack first, since a later iteration may go deeper than the first (L2233: 3648 bytes in a combined run, where
    -- what ran before decided how far the collection shrank it).
    -- shortcut: 2000 small frames cover the specs' paths; raise it if a measured path ever regrows the stack again
    deep(2000)
    -- every local is declared first: both calls then run at one stack depth, so the first absorbs all of it
    local ok, err, before, after = true, nil, 0, 0
    ok, err = pcall(loop, 1)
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
