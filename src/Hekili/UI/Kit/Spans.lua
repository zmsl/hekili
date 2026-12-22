local _, ns = ...
-- UI/Kit/Spans.lua (APL editor plan, lane K0): K.ColorSpans, the one place spans become colour codes and link zones.
-- Pure (busted loads it after Style.lua alone); it knows no language: a span is { from, to, kind, key } (byte
-- positions, first to last), a kind's colour is the caller's theme token.

local K = ns.UIKit or {}
ns.UIKit = K

local ipairs, concat = ipairs, table.concat

--- `text` with each span in its kind's colour (`colors` { [kind] = theme token }; none: plain), and the caret's place in
--- the markup when `o.cursor` (bytes before it in `text`) is given. `o.links`: a span with a key becomes the link zone
--- |Hkitspan:<its index in `spans`>|h, so a hover or click leads back to the span and its key. Spans come in order; one
--- that is empty, outside the text or over the one before is skipped. `o.escape`: the text is plain, so its own "|" is
--- drawn (else the caller has escaped it). The caret goes behind the codes that end a colour and before the ones that
--- start one: next to a code's own letters a key would take one of them (Formatting.lua, FormatCode's note).
function K.ColorSpans(text, spans, colors, o)
    local out, n, len = {}, 0, 0
    local cursor, at = o and o.cursor, nil
    local pos = 1 -- the next byte of `text` to write
    local function add(s)
        n = n + 1
        out[n], len = s, len + #s
    end
    local function bytes(from, to)
        local b = text:sub(from, to)
        return o and o.escape and b:gsub("|", "||") or b
    end
    local function copy(from, to) -- the text's own bytes: the caret goes right behind its byte
        if cursor and cursor >= from and cursor <= to then
            at = len + #bytes(from, cursor)
        end
        add(bytes(from, to))
    end
    for i, s in ipairs(spans or {}) do
        if s.from >= pos and s.to >= s.from and s.to <= #text then
            if s.from > pos then
                copy(pos, s.from - 1)
            end
            local code = colors and K.ColorCode(colors[s.kind])
            local link = o and o.links and s.key ~= nil
            if code then
                add(code)
            end
            if link then
                add("|Hkitspan:" .. i .. "|h")
            end
            copy(s.from, s.to)
            if link then
                add("|h")
            end
            if code then
                add("|r")
            end
            if cursor == s.to then
                at = len
            end
            pos = s.to + 1
        end
    end
    if pos <= #text then
        copy(pos, #text)
    end
    if cursor then
        at = at or 0 -- before the first byte
    end
    return concat(out), at
end
