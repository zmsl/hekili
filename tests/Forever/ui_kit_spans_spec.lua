-- tests/Forever/ui_kit_spans_spec.lua (APL editor plan, lane K0; design V86): K.ColorSpans, the one place spans become
-- colour codes and link zones. Pure; also on PUC. The markup without its colours and links is the text.
local function kit()
    local ns = {}
    for _, f in ipairs({ "Style", "Spans" }) do
        assert(loadfile("src/Hekili/UI/Kit/" .. f .. ".lua"))("Hekili", ns)
    end
    return ns.UIKit
end

local function strip(s)
    return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", ""))
end

-- what the client draws of coloured text, read from the left as it reads it: || is one |
local function shown(s)
    local out, pos = {}, 1
    while pos <= #s do
        local two = s:sub(pos, pos + 1)
        local skip = two == "|c" and 10 or two == "|r" and 2 or 0
        if skip == 0 then
            out[#out + 1] = s:sub(pos, pos)
            skip = two == "||" and 2 or 1
        end
        pos = pos + skip
    end
    return table.concat(out)
end

for _, vm in ipairs({ "", " #puc" }) do
    describe("the UI kit spans" .. vm, function()
        local K = kit()
        local colors = { name = "link", num = "gold" }
        local text = "buff.x.up & 30"
        local spans = {
            { from = 1, to = 9, kind = "name", key = "buff.x.up" },
            { from = 11, to = 11, kind = "op" },
            { from = 13, to = 14, kind = "num" },
        }

        it("colours each span by its kind's theme token; a kind with no colour stays plain", function()
            assert.are.equal("|cff71d5ffbuff.x.up|r & |cffffd10030|r", (K.ColorSpans(text, spans, colors)))
            assert.are.equal("plain", (K.ColorSpans("plain", {}, colors)))
            assert.are.equal("", (K.ColorSpans("", nil, nil)))
        end)

        it("makes a link zone, numbered by its span, of each span with a key", function()
            local s = K.ColorSpans(text, spans, colors, { links = true })
            assert.are.equal("|cff71d5ff|Hkitspan:1|hbuff.x.up|h|r & |cffffd10030|r", s)
            assert.are.equal("|Hkitspan:1|hbuff.x.up|h & 30", (K.ColorSpans(text, spans, {}, { links = true })))
        end)

        it("maps the caret: right behind its byte, and behind the code that ends a colour, never before it", function()
            for cursor = 0, #text do
                local s, at = K.ColorSpans(text, spans, colors, { cursor = cursor })
                assert.are.equal(text:sub(1, cursor), strip(s:sub(1, at)), "caret " .. cursor)
                assert.are_not.equal("|r", s:sub(at + 1, at + 2), "caret " .. cursor) -- a key there would eat the code
                assert.is_nil(s:sub(1, at):match("|cff%x%x%x%x%x%x$"), "caret " .. cursor)
            end
            assert.is_nil(select(2, K.ColorSpans(text, spans, colors)))
        end)

        it("escape: a | of the text shows as one, the spans and the caret stay the plain text's", function()
            local t = "a|b.up|30"
            local s = { { from = 3, to = 6, kind = "name", key = "k" }, { from = 7, to = 7, kind = "num" } }
            assert.are.equal(
                "a|||cff71d5ff|Hkitspan:1|hb.up|h|r|cffffd100|||r30",
                (K.ColorSpans(t, s, colors, { escape = true, links = true }))
            )
            for cursor = 0, #t do
                local m, at = K.ColorSpans(t, s, colors, { escape = true, cursor = cursor })
                assert.are.equal(t:sub(1, cursor), shown(m:sub(1, at)), "caret " .. cursor)
            end
        end)

        it("neighbours of one kind are one span: a letter given byte by byte stays whole", function()
            local t = "aé|ü 3"
            local bytewise, whole = {}, { { from = 1, to = 6, kind = "name" }, { from = 8, to = 8, kind = "num" } }
            for i = 1, 6 do
                bytewise[i] = { from = i, to = i, kind = "name" }
            end
            bytewise[7] = whole[2]
            for cursor = 0, #t do
                local o = { escape = true, cursor = cursor }
                assert.are.same({ K.ColorSpans(t, whole, colors, o) }, { K.ColorSpans(t, bytewise, colors, o) })
            end
            -- another kind, a gap or a zone parts them
            assert.are.equal("|cff71d5ffa|r|cffffd100b|r", (K.ColorSpans("ab", {
                { from = 1, to = 1, kind = "name" },
                { from = 2, to = 2, kind = "num" },
            }, colors)))
            local parted = { { from = 1, to = 1, kind = "name" }, { from = 3, to = 3, kind = "name" } }
            assert.are.equal("|cff71d5ffa|r |cff71d5ffb|r", (K.ColorSpans("a b", parted, colors)))
            assert.are.equal(
                "|cff71d5ff|Hkitspan:1|ha|h|r|cff71d5ff|Hkitspan:2|hb|h|r|cff71d5ffc|r",
                (
                    K.ColorSpans("abc", {
                        { from = 1, to = 1, kind = "name", key = 1 },
                        { from = 2, to = 2, kind = "name", key = 2 },
                        { from = 3, to = 3, kind = "name" },
                    }, colors, { links = true })
                )
            )
        end)

        it("a zone right behind a span of its colour starts a code of its own", function()
            assert.are.equal("|cff71d5ffa|r|cff71d5ff|Hkitspan:2|hb|h|r", (K.ColorSpans("ab", {
                { from = 1, to = 1, kind = "name" },
                { from = 2, to = 2, kind = "name", key = 2 },
            }, colors, { links = true })))
        end)

        it("stripped of colours and links, equals the text for any spans, bad ones skipped", function()
            math.randomseed(1221)
            local kinds = { "name", "num", "op" }
            for _ = 1, 300 do
                local t, list = {}, {}
                for i = 1, math.random(0, 30) do
                    t[i] = string.char(math.random(97, 122))
                end
                t = table.concat(t)
                for i = 1, math.random(0, 6) do
                    local from = math.random(-2, 32)
                    list[i] = { from = from, to = from + math.random(-1, 8), kind = kinds[math.random(3)], key = i }
                end
                assert.are.equal(t, strip((K.ColorSpans(t, list, colors, { links = true }))))
            end
        end)
    end)
end
