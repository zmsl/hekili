-- tests/Game/harness/div_zero.lua (L2478): a compiled condition's x/0 raises here, as in the game. Stock Lua and LuaJIT
-- answer inf or nan, so no test could see a shipped line divide by zero. `headless.new({ divZero = true })` wraps the
-- divisor of every `/` in the text Hekili:Loadstring compiles; the stored text (Emulated, RecheckScript, the goldens)
-- is the shipped one. Modulo is only seen by M.rewrite's caller: whether the game raises on x%0 was never measured.
-- Not covered: a division in the engine's or a pack's own code (a state expression, an aura's meta function).
local M = {}

local function nonzero(v)
    if v == 0 then
        error("Division by zero", 2)
    end
    return v
end

local rewrite

-- the end of the bracket opened at `i`
local function closing(s, i)
    local open, depth = s:sub(i, i), 0
    local close = open == "(" and ")" or "]"
    while i <= #s do
        local c = s:sub(i, i)
        if c == "'" or c == '"' then
            i = assert(s:find(c, i + 1, true), "an open quote")
        elseif c == open then
            depth = depth + 1
        elseif c == close then
            depth = depth - 1
            if depth == 0 then
                return i
            end
        end
        i = i + 1
    end
    error("an open bracket in " .. s)
end

-- the end of the operand that starts at `i`: signs, a number, or a name or bracket with its .x [..] (..) chain, and `^`
local function operand(s, i)
    i = s:match("^[%s%-]*()", i)
    local num = s:match("^%d[%w%.]*()", i) or s:match("^%.%d+()", i)
    if num then
        i = num
    else
        i = s:sub(i, i) == "(" and closing(s, i) + 1
            or assert(s:match("^[%a_][%w_]*()", i), "no operand at " .. i .. " of " .. s)
        while true do
            local dot = s:match("^%.[%a_][%w_]*()", i)
            if dot then
                i = dot
            elseif s:find("^[%[%(]", i) then
                i = closing(s, i) + 1
            else
                break
            end
        end
    end
    local pow = s:match("^%s*%^()", i)
    return pow and operand(s, pow) or i
end

--- Lua text `s` with the divisor of each `/` in NONZERO(..), and the divisors' texts.
function M.rewrite(s, divisors)
    divisors = divisors or {}
    return rewrite(s, divisors), divisors
end

rewrite = function(s, divisors)
    local out, i, from = {}, 1, 1
    while i <= #s do
        local c = s:sub(i, i)
        if c == "'" or c == '"' then
            i = assert(s:find(c, i + 1, true), "an open quote") + 1
        elseif s:find("^%-%-", i) then
            i = s:find("\n", i, true) or #s + 1
        elseif c == "/" then
            local stop = operand(s, i + 1)
            local text = s:sub(i + 1, stop - 1)
            divisors[#divisors + 1] = text
            out[#out + 1] = s:sub(from, i) .. "NONZERO(" .. rewrite(text, divisors) .. ")"
            i, from = stop, stop
        else
            i = i + 1
        end
    end
    out[#out + 1] = s:sub(from)
    return table.concat(out)
end

--- The mode on in `core` (before login, so the load's own dry run raises too).
function M.on(core)
    local plain = core.Loadstring
    function core:Loadstring(str)
        if not str:find("/", 1, true) then
            return plain(self, str)
        end
        local fn, err = plain(self, str)
        if type(fn) ~= "function" then
            return fn, err
        end
        -- the text as a function inside a chunk: the caller sets its environment, NONZERO stays an upvalue
        local chunk = assert(loadstring("local NONZERO = ... return function(...) " .. M.rewrite(str) .. "\nend"))
        return chunk(nonzero)
    end
end

return M
