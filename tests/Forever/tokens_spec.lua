-- tests/Forever/tokens_spec.lua (SET-G step T): the core token resolver alone, with fake kinds. One resolver serves the
-- kit's controls, chat and the old options page; the kinds (spell, item) are registered by the UI kit, not named here.
local function core()
    _G.TokensSpecAddon = {}
    assert(loadfile("src/Hekili/Engine/Tokens.lua"))("TokensSpecAddon", {})
    return _G.TokensSpecAddon
end

describe("Hekili:ResolveTokens", function()
    local H, loaded
    before_each(function()
        H = core()
        loaded = { [1] = true }
        H:RegisterToken("spell", function(arg)
            local id = tonumber(arg)
            if not id or id == 0 then
                return false
            end
            return loaded[id] and ("[icon" .. id .. " S" .. id .. "]") or nil
        end, function(arg)
            return loaded[tonumber(arg)] and ("S" .. arg) or nil
        end)
        H:RegisterToken("tag", function(arg)
            return "<" .. arg .. ">"
        end)
    end)

    it("resolves several kinds in one string", function()
        local s, loading = H:ResolveTokens("Use {spell:1} then {tag:a b} now.")
        assert.are.equal("Use [icon1 S1] then <a b> now.", s)
        assert.is_false(loading)
    end)

    it("leaves an unknown kind, a malformed token and non-token text as written", function()
        local text = "{aura:5} {spell} {spell:} {sp3ll:1} {1:2} plain {tag"
        local s, loading = H:ResolveTokens(text)
        assert.are.equal("{aura:5} {spell} {spell:} {sp3ll:1} {1:2} plain {tag", s)
        assert.is_false(loading)
        assert.are.equal("", (H:ResolveTokens(nil)))
    end)

    it("leaves a token whose argument the kind cannot read as written (non-numeric, zero)", function()
        local s, loading = H:ResolveTokens("{spell:x} {spell:0} {spell:1}")
        assert.are.equal("{spell:x} {spell:0} [icon1 S1]", s)
        assert.is_false(loading)
    end)

    it("shows the argument and reports loading until the client has the data, then resolves", function()
        local s, loading = H:ResolveTokens("{spell:2} and {tag:t}")
        assert.are.equal("2 and <t>", s)
        assert.is_true(loading)
        loaded[2] = true
        s, loading = H:ResolveTokens("{spell:2} and {tag:t}")
        assert.are.equal("[icon2 S2] and <t>", s)
        assert.is_false(loading)
    end)

    it("plain mode uses the plain form, or the one form when a kind has none", function()
        local s, loading = H:ResolveTokens("{spell:1} {tag:z} {spell:9}", "plain")
        assert.are.equal("S1 <z> 9", s)
        assert.is_true(loading)
    end)

    it("refuses a duplicate or malformed registration", function()
        assert.has_error(function()
            H:RegisterToken("spell", function() end)
        end)
        assert.has_error(function()
            H:RegisterToken("bad1", function() end)
        end)
        assert.has_error(function()
            H:RegisterToken("ok", "not a function")
        end)
    end)

    it("ResolveTokensWith resolves against a given set, not the registry", function()
        local s = H:ResolveTokensWith({
            own = function(a)
                return a:upper()
            end,
        }, "{own:ab} {tag:q}")
        assert.are.equal("AB {tag:q}", s)
    end)
end)
