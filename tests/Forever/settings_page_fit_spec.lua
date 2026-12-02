-- tests/Forever/settings_page_fit_spec.lua (lane SET-G): every specialization's settings page, in every language,
-- at the narrowest and the widest width the kit specs test (tests/Forever/ui_kit_fit_spec.lua: 300 and 1100), with
-- font strings that measure (H.FontMetrics) and the Forever client's spell names of that language
-- (tests/Forever/fixtures/spell_client_names.lua), its advanced settings shown: no text is truncated, a field's label
-- beside its control takes at most two lines, every card has a title, and each label is a short name (at most 40
-- characters as the player reads it, no colon of our own) with a tooltip (memory settings-label-style).
local headless = require("Game.harness.headless")
local fake = require("Game.State.helpers.fake_api")
local addons = require("helpers.addons")
local NAMES = dofile("tests/Forever/fixtures/spell_client_names.lua")

local CW, LH = 7, 14 -- the kit specs' metrics
local WIDTHS = { 300, 420, 520, 620, 1100 }
local MAX = 40
local LOCALES = { "enUS", "deDE", "esES", "frFR", "itIT", "zhCN" }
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

-- a class boot in `locale` whose client names the fixture's spells as that language's client does
local function boot(token, locale)
    local new = fake.new
    fake.new = function(...)
        local api, ctl = new(...)
        local info = api.C_Spell.GetSpellInfo
        api.C_Spell.GetSpellInfo = function(id)
            local i = info(id)
            if i and NAMES[id] then
                i.name = NAMES[id][locale]
            end
            return i
        end
        return api, ctl
    end
    local c = CLASSES[token]
    local ok, H = pcall(headless.new, {
        character = { class = token, classID = c[1], specID = c[2], level = 60, race = "Dwarf" },
        locale = locale,
    })
    fake.new = new
    assert(ok, H)
    assert.are.same({}, H.loadErrors)
    H.Hekili:EmbedSpecOptions()
    H.Hekili:EmbedPackOptions()
    H.FontMetrics(CW, LH)
    H.Hekili.DB.profile.settingsAdvanced = true -- every advanced setting shows
    return H
end

-- a colon of ours: ASCII or the full-width one (zhCN)
local function colon(s)
    return s:find(":", 1, true) or s:find("：", 1, true)
end

-- the characters a player reads: a spell token as its client name, markup dropped
local function readable(s, abilities, locale)
    s = s:gsub("{spell:(%d+)}", function(id)
        local n = NAMES[tonumber(id)]
        return n and n[locale] or ("Spell " .. id)
    end)
    s = s:gsub("{item:%d+}", "Item")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    for _, a in pairs(abilities) do -- the game's own colon ("Power Word: Shield") is not ours
        local name = type(a) == "table" and a.name
        if type(name) == "string" and colon(name) then
            s = s:gsub(name:gsub("%p", "%%%0"), "")
        end
    end
    local _, n = s:gsub("[^\128-\191]", "")
    return s, n
end

-- every widget under `w` (the header's columns too)
local function widgets(w, out, seen)
    out, seen = out or {}, seen or {}
    if type(w) ~= "table" or seen[w] then
        return out
    end
    seen[w] = true
    out[#out + 1] = w
    for _, c in ipairs(w.children or {}) do
        widgets(c, out, seen)
    end
    for _, c in ipairs(w.left or {}) do
        widgets(c, out, seen)
    end
    for _, r in ipairs(w.rows or {}) do
        for _, c in ipairs(type(r) == "table" and r.children or {}) do
            widgets(c, out, seen)
        end
    end
    return out
end

-- the measured font strings a widget holds (a field, or a list of them)
local function strings(w)
    local out = {}
    local function add(v)
        if type(v) == "table" and rawget(v, "__text") ~= nil then
            out[#out + 1] = v
        end
    end
    for _, v in pairs(w) do
        add(v)
        if type(v) == "table" and rawget(v, "__text") == nil and v[1] ~= nil then
            for _, x in ipairs(v) do
                add(x)
            end
        end
    end
    return out
end

local function supported(H)
    local out = {}
    for _, t in ipairs(H.Hekili.Engine.Registry.Kit().trees) do
        if not t.unsupported then
            out[#out + 1] = t
        end
    end
    return out
end

describe("every settings page fits", function()
    for _, name in ipairs(addons.CONTENT) do
        local token = name:match("^Hekili_(%a+)$"):upper()
        if CLASSES[token] then
            for _, locale in ipairs(LOCALES) do
                it(token .. " in " .. locale .. ": nothing truncates, short labels, titled cards", function()
                    local H = boot(token, locale)
                    local P, AceGUI = H.ns.SettingsPage, H.env.LibStub("AceGUI-3.0")
                    local abilities, bad = H.Hekili.Class.abilities, {}
                    local runs = {} -- (lane SET-E) each tree on the tab it opens on, then on each other tab (review M-1)
                    for _, tree in ipairs(supported(H)) do
                        runs[#runs + 1] = { tree = tree }
                        local strip = P.View(P.Context(tree.id), P.Store(tree.id)).tabs
                        for _, t in ipairs(strip and strip.tabs or {}) do
                            if not t.selected then
                                runs[#runs + 1] = { tree = tree, tab = t.name }
                            end
                        end
                    end
                    for _, run in ipairs(runs) do
                        local tree = run.tree
                        local where = locale .. " " .. tree.key .. (run.tab and (" tab " .. run.tab) or "")
                        P.picked[tree.id] = run.tab
                                and { tab = run.tab, running = H.Hekili.DB.profile.specs[tree.id].package }
                            or nil
                        -- the controllers' tree: labels, tooltips, titles
                        local ctx = P.Context(tree.id)
                        local view = P.View(
                            ctx,
                            P.Store(tree.id, function()
                                return ctx.tab
                            end)
                        )
                        for i = 2, #view.children do
                            local card = view.children[i]
                            if card.type ~= "card" then -- (lane SET-E) the priority tabs, a tab's one line
                                card = { id = card.id, title = "-", children = {} }
                            end
                            if type(card.title) ~= "string" or card.title == "" then
                                bad[#bad + 1] = where .. " " .. card.id .. ": no title"
                            elseif colon(readable(card.title, abilities, locale)) then
                                bad[#bad + 1] = ("%s card %q: a colon"):format(where, card.title)
                            end
                            for _, f in ipairs(card.children) do
                                if f.type ~= "divider" then
                                    local s, n = readable(f.label, abilities, locale)
                                    if n > MAX or colon(s) then
                                        bad[#bad + 1] = ("%s %s: %q (%d)"):format(where, f.key, s, n)
                                    end
                                    if type(f.tooltip) ~= "string" or f.tooltip == "" then
                                        bad[#bad + 1] = where .. " " .. f.key .. ": no tooltip"
                                    end
                                end
                            end
                        end
                        -- the page drawn
                        for _, width in ipairs(WIDTHS) do
                            local page = AceGUI:Create("HekiliSettingsPage")
                            page:SetCustomData(tree.id)
                            page:SetWidth(width)
                            local n = 0
                            for _, w in ipairs(widgets(page)) do
                                for _, fs in ipairs(strings(w)) do
                                    n = n + 1
                                    if fs:IsTruncated() then
                                        bad[#bad + 1] = ("%s @%d %s truncates %q"):format(
                                            where,
                                            width,
                                            tostring(w.type),
                                            fs:GetText()
                                        )
                                    end
                                end
                                if
                                    w.kit
                                    and w.label
                                    and (w.oneLine or w.type == "HekiliKitToggle")
                                    and w.label:GetStringHeight() > 2 * LH
                                then
                                    bad[#bad + 1] = ("%s @%d three lines %q"):format(where, width, w.label:GetText())
                                end
                                -- a drop-down shows its longest entry whole: its text area is 36 narrower than it
                                -- (the stock text is anchored, so no font string reports it truncated). At the
                                -- narrowest width only a drop-down that already has its whole row may fall short (the
                                -- header's Priority beside its spyglass, a card's under its label): the page's width,
                                -- not the layout, cuts it (listed for the owner in the lane's report)
                                -- (the bare header drop-down is SET-H's approved squeeze, cut up to about 620 wide:
                                -- listed for the owner too; a card's drop-down must hold its entry from 420 up)
                                local whole = w.type == "HekiliKitChoice"
                                    and width < WIDTHS[#WIDTHS]
                                    and (w:Bare() or (width == WIDTHS[1] and not w.oneLine))
                                if
                                    w.type == "HekiliKitChoice"
                                    and not whole
                                    and w.dd.frame.width < w:ItemWidth() - 8
                                then
                                    bad[#bad + 1] = ("%s @%d drop-down %s %d < %d"):format(
                                        where,
                                        width,
                                        tostring(w.rawLabel),
                                        w.dd.frame.width,
                                        w:ItemWidth() - 8
                                    )
                                end
                            end
                            assert.is_true(n > 10, where)
                            AceGUI:Release(page)
                        end
                    end
                    assert.are.same({}, H.errors)
                    assert.are.same({}, bad)
                end)
            end
        end
    end
end)
