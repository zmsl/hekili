-- tests/Forever/settings_apl_line_spec.lua (lane SET-S, owner 11-30): a spec setting's tooltip ends with a dim line
-- "In APL: settings.<key>" (the code a priority reads it by); the header controls and anything a priority cannot reach
-- have none. Decided by the real resolver: for every field of every supported spec's page, the line shows exactly
-- where `settings.<key>` evaluated through the simulation's state (Engine.FillSettings into Engine.effective, which
-- state.settings reads) gives that field's stored value.
local headless = require("Game.harness.headless")
local addons = require("helpers.addons")

local FERAL = 100112
local CLASSES = {
    WARRIOR = { 1, 1491 },
    PALADIN = { 2, 1486 },
    HUNTER = { 3, 1484 },
    ROGUE = { 4, 1488 },
    PRIEST = { 5, 1487 },
    SHAMAN = { 7, 1489 },
    MAGE = { 8, 1485 },
    WARLOCK = { 9, 1490 },
    DRUID = { 11, 1483 },
}

local function boot(token)
    local c = CLASSES[token]
    local H = headless.new({ character = { class = token, classID = c[1], specID = c[2], level = 60, race = "Dwarf" } })
    assert.are.same({}, H.loadErrors)
    H.Hekili:EmbedSpecOptions()
    H.Hekili:EmbedPackOptions()
    return H
end

-- every node of the view tree that has a key (the header's columns and rows too)
local function fields(tree)
    local out = {}
    local function walk(n)
        if n.key then
            out[#out + 1] = n
        end
        for _, c in ipairs(n.children or {}) do
            walk(c)
        end
        for _, c in ipairs(n.left or {}) do
            walk(c)
        end
        for _, r in ipairs(n.rows or {}) do
            walk(r)
        end
    end
    walk(tree)
    return out
end

-- `settings.<key>` as an APL reads it, for spec `id` under its selected priority
local function read(H, id, key)
    local E, R, S = H.Hekili.Engine, H.Hekili.Engine.Registry, H.Hekili.State
    local sp = H.Hekili.DB.profile.specs[id]
    E.FillSettings(E.effective, sp, R.Specs()[id].settings, H.ns.PackID(sp.package))
    rawset(S.settings, "spec", { abilities = {}, items = {} }) -- the sim's active-spec marker (Activation.lua): the store's values answer
    local v = S.settings[key]
    rawset(S.settings, "spec", nil)
    return v
end

describe("the APL line of a setting's tooltip", function()
    for _, name in ipairs(addons.CONTENT) do
        local token = name:match("^Hekili_(%a+)$"):upper()
        if CLASSES[token] then
            it("shows exactly where settings.<key> reads the field's value (" .. token .. ")", function()
                local H = boot(token)
                local P, L = H.ns.SettingsPage, H.ns.L
                local shown, hidden = 0, 0
                for _, t in ipairs(H.Hekili.Engine.Registry.Kit().trees) do
                    if not t.unsupported then
                        local store = P.Store(t.id)
                        for _, f in ipairs(fields(P.View(P.Context(t.id), store))) do
                            local where = t.key .. " " .. f.key
                            local line = L["In APL: %s"]:format("settings." .. f.key)
                            local has = f.footer ~= nil and f.footer:sub(-#line) == line
                            if has then
                                shown = shown + 1
                                assert.are.equal(f.value, read(H, t.id, f.key), where) -- reachable, the stored value
                                if f.type == "toggle" then -- a changed value reaches the APL too
                                    store.set(f.key, not f.value)
                                    assert.are.equal(not f.value, read(H, t.id, f.key), where)
                                    store.set(f.key, f.value)
                                end
                            else
                                hidden = hidden + 1
                                assert.is_nil(read(H, t.id, f.key), where) -- not reachable: no line
                                assert.is_falsy((f.footer or ""):find("In APL", 1, true), where)
                            end
                        end
                    end
                end
                assert.is_true(shown > 0)
                assert.is_true(hidden > 0) -- Priority, Disable, the potion
                assert.are.same({}, H.errors)
            end)
        end
    end

    it("is the footer's last line, the key untranslated, on Feral's settings and none of the header's", function()
        local H = boot("DRUID")
        local P = H.ns.SettingsPage
        local byKey = {}
        for _, f in ipairs(fields(P.View(P.Context(FERAL), P.Store(FERAL)))) do
            byKey[f.key] = f
        end
        local bark = byKey.barkskin_cat_health
        assert.is_truthy(bark)
        assert.are.equal(
            "|cffffd100Default:|r " .. bark.default .. "\nIn APL: settings.barkskin_cat_health",
            bark.footer
        )
        for _, k in ipairs({ "package", "disabled", "potion" }) do
            assert.is_falsy((byKey[k].footer or ""):find("In APL", 1, true), k)
        end
    end)

    -- the fit: a long key wraps in the tooltip (AddLine's wrap flag), never cut: the whole text is the one dim line
    it("draws the whole line as one wrapping dim tooltip line", function()
        local H = boot("DRUID")
        local AceGUI = H.env.LibStub("AceGUI-3.0")
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        page:SetWidth(300)
        local lines = {}
        rawset(H.env.GameTooltip, "AddLine", function(_, text, _, _, _, wrap)
            lines[#lines + 1] = { text, wrap }
        end)
        local n = 0
        for _, w in ipairs(page.fields) do
            if w.node.apl then
                n = n + 1
                lines = {}
                w.widget:ShowTooltip()
                local last = lines[#lines]
                assert.is_true(last[2], w.node.key) -- wraps
                assert.is_truthy(last[1]:find("In APL: settings." .. w.node.key, 1, true), w.node.key)
            end
        end
        assert.is_true(n > 5)
        AceGUI:Release(page)
    end)
end)
