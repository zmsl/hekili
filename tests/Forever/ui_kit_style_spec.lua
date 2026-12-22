-- tests/Forever/ui_kit_style_spec.lua (UI kit core, lane B; review 2.3, 6 rows 13-14): the style validator rejects an
-- unknown key, a key not built yet, an unknown token and a wrong value type (a silent typo is how layouts drift); the
-- token resolver turns {spell:id} / {item:id} into icon + name and reports what the client has not loaded yet.
local function files(...)
    local ns = {}
    for _, f in ipairs({ ... }) do
        assert(loadfile("src/Hekili/UI/Kit/" .. f .. ".lua"))("Hekili", ns)
    end
    return ns.UIKit
end

-- the core resolver (Engine/Tokens.lua), loaded onto a table of its own: the kit gets it from its caller
local function resolver()
    local was, host = rawget(_G, "Hekili"), {}
    _G.Hekili = host
    assert(loadfile("src/Hekili/Engine/Tokens.lua"))("Hekili", {})
    _G.Hekili = was
    return host
end

local K = files("Style", "Solver", "Tokens")
K.UseResolver(resolver())

describe("the UI kit style validator", function()
    local function bad(style, pattern)
        local ok, err = K.ValidateStyle(style)
        assert.is_false(ok)
        assert.is_truthy(err:find(pattern, 1, true), err)
    end

    it("accepts every built key in its forms", function()
        for _, s in ipairs({
            {},
            { layout = "grid", columns = 2, gap = "m", padding = "l", border = { size = 1, color = "line" } },
            { layout = "grid", columns = { minWidth = 140 }, gap = { row = 4, column = "s" }, background = "box" },
            {
                layout = "grid",
                columns = { 22, "label", "fill", { width = "field", min = 120 }, { width = "fill", min = "action" } },
            },
            { layout = "stack", direction = "row", align = "center", justify = "between", wrap = true },
            { span = "full", margin = { 1, 2, 3, 4 }, grow = 1 },
            { span = 2, padding = 0, border = false, background = false, maxWidth = 640 },
        }) do
            local ok, err = K.ValidateStyle(s)
            assert.is_true(ok, err)
        end
    end)

    it("rejects an unknown key, and names a key that is not built yet", function()
        bad({ pading = 4 }, "unknown style key 'pading'")
        bad({ alignSelf = "start" }, "style key 'alignSelf' is not built yet")
        bad({ width = "50%" }, "style key 'width' is not built yet")
        bad({ minWidth = 10 }, "style key 'minWidth' is not built yet")
    end)

    it("rejects an unknown token and a wrong value type", function()
        bad({ gap = "huge" }, "unknown spacing token 'huge' in gap")
        bad({ background = "red" }, "unknown colour token 'red' in background")
        bad({ border = { size = 1, color = "purple" } }, "unknown colour token 'purple' in border")
        bad({ border = { size = -1, color = "line" } }, "border")
        bad({ layout = "flex" }, "layout")
        bad({ columns = 0 }, "columns")
        bad({ columns = { minWidth = 0 } }, "columns")
        bad({ span = 0 }, "span")
        bad({ grow = -1 }, "grow")
        bad({ wrap = "yes" }, "wrap")
        bad({ padding = { 1, 2, 3 } }, "padding")
        bad({ margin = -2 }, "margin")
        bad({ maxWidth = 0 }, "maxWidth")
        bad("grid", "style")
        bad({ gap = { rows = 4 } }, "gap")
        bad({ gap = { row = 4, colum = 4 } }, "gap")
        bad({ border = { size = 1, color = "line", style = "x" } }, "border")
        bad({ columns = { minWidth = 100, x = 1 } }, "columns")
        for _, v in ipairs({
            {},
            { "wide" },
            { -1 },
            { 10, minWidth = 5 },
            { { width = 10, max = 5 } },
            { { min = 5 } },
            { { width = "fill", min = "fill" } },
        }) do
            bad({ columns = v }, "columns")
        end
    end)

    it("validates every control's default style when it is built", function()
        assert.has_error(function()
            K.MergeStyle(nil, { gap = { rows = 4 } })
        end)
    end)

    it("merges an override over a control's defaults, raising on a bad override", function()
        local d = { layout = "grid", columns = 2, gap = "m" }
        local s = K.MergeStyle(d, { columns = 3 })
        assert.are.same({ layout = "grid", columns = 3, gap = "m" }, s)
        assert.are.same({ layout = "grid", columns = 2, gap = "m" }, d) -- the defaults are never written
        assert.has_error(function()
            K.MergeStyle(d, { colums = 3 })
        end)
    end)

    it("reads spacing and colour tokens from the one theme table", function()
        assert.are.same({ xs = 2, s = 4, m = 8, l = 12, xl = 16, column = 32 }, K.Theme.space)
        assert.are.equal(8, K.Space("m"))
        assert.are.equal(5, K.Space(5))
        assert.are.equal(0, K.Space(nil))
        for _, name in ipairs({ "gold", "text", "dim", "line", "box", "bg", "advanced", "link", "good" }) do
            local c = K.Color(name)
            assert.are.equal(3, #c, name)
        end
        assert.are.same({ 1, 0.82, 0 }, K.Color("gold"))
    end)
end)

describe("the UI kit form and list sizes (12b)", function()
    it("are named values in the theme: layout checks read them, never type them again", function()
        local form = { control = 32, issue = 16, header = 34, label = 230, field = 300, action = 28 }
        form.row, form.indent = 24, 22 -- a list's
        assert.are.same(form, K.Theme.size)
        -- sizes are no spacing tokens: a style cannot name one by mistake
        for name in pairs(K.Theme.size) do
            assert.is_nil(K.Theme.space[name])
        end
    end)
end)

describe("the UI kit token resolver", function()
    it("comes from the caller: without one a text shows as written, nil as nothing", function()
        local bare = files("Style", "Solver", "Tokens")
        assert.are.same({ "Use {spell:1}", false }, { bare.Resolve("Use {spell:1}") })
        assert.are.same({ "", false }, { bare.Resolve(nil) })
        bare.UseResolver({
            RegisterToken = function() end,
            ResolveTokens = function(_, text)
                return "<" .. text .. ">", false
            end,
        })
        assert.are.same({ "<x>", false }, { bare.Resolve("x") })
    end)

    local loaded = { spell = { [1] = "|TS1|t One" }, item = { [7] = "|TI7|t Seven" } }
    local lookup = {
        spell = function(id)
            return loaded.spell[id]
        end,
        item = function(id)
            return loaded.item[id]
        end,
    }

    it("turns spell and item tokens into the lookup's markup", function()
        local s, missing = K.ResolveText("Use {spell:1} and {item:7}.", lookup)
        assert.are.equal("Use |TS1|t One and |TI7|t Seven.", s)
        assert.is_false(missing)
    end)

    it("shows the id and reports missing data for a spell or item the client has not loaded", function()
        local s, missing = K.ResolveText("{spell:2} then {item:8}", lookup)
        assert.are.equal("2 then 8", s)
        assert.is_true(missing)
    end)

    it("leaves text without tokens, and malformed or zero ids, as written", function()
        assert.are.equal("plain {text}", (K.ResolveText("plain {text}", lookup)))
        local s, missing = K.ResolveText("{spell:0} {spell:x} {aura:1}", lookup)
        assert.are.equal("{spell:0} {spell:x} {aura:1}", s)
        assert.is_false(missing)
        assert.are.equal("", (K.ResolveText(nil, lookup)))
    end)
end)
