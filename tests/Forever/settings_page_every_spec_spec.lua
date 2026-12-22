-- tests/Forever/settings_page_every_spec_spec.lua (lane SET-G): every supported specialization's Specialization
-- Settings tab is the settings page on the UI kit, and no setting is lost on the way. For each class pack and each
-- spec it declares `settingsPage` on: the keys of the old AceConfig page (Hekili.settingsPageOff, every entry a player
-- sees: the registered settings, Priority and its spyglass, Potion, Activate / the Active marker, Disable) are the
-- page's keys; each field shows the old entry's value and the registration's default; while the page shows, every old
-- entry is hidden (the kill switch shows them again). A setting the old page hides (its own `hidden`: Desperate
-- Prayer's threshold, a Dwarf's) is hidden on the page too.
local headless = require("Game.harness.headless")
local addons = require("helpers.addons")

-- [class token] = { client class id, the client's pseudo-spec id } (as tests/Forever/helpers/enus_text.lua)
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

-- the old page's entries a player uses, by the page's key: a setting's own key, else this
local OLD = {
    package = "package",
    openPackage = "open",
    potion = "potion",
    enabled = "disabled",
    activate = "active", -- the button while another spec is active,
    activeMarker = "active", -- the marker while this one is: the page's Active box
}
local INPUT = { toggle = true, range = true, select = true, execute = true }

local function boot(token, race)
    local c = CLASSES[token]
    local H = headless.new({ character = { class = token, classID = c[1], specID = c[2], level = 60, race = race } })
    assert.are.same({}, H.loadErrors)
    H.Hekili:EmbedSpecOptions()
    H.Hekili:EmbedPackOptions()
    return H
end

local function core(H, key)
    return H.Hekili.Options.args.packs.plugins.specializations[key].args.core
end

-- every entry of the spec's tab: { key, option }
local function entries(c)
    local out = {}
    for k, o in pairs(c.args) do
        out[#out + 1] = { k, o }
    end
    for k, o in pairs(c.plugins and c.plugins.settings or {}) do
        out[#out + 1] = { k, o }
    end
    return out
end

local function hidden(o, info)
    if type(o.hidden) == "function" then
        return o.hidden(info) and true or false
    end
    return o.hidden == true
end

-- the old page's keys (the kill switch on): the shown inputs, and the Active marker
local function oldKeys(H, tree)
    H.Hekili.settingsPageOff = true
    local set = {}
    for _, kv in ipairs(entries(core(H, tree.key))) do
        local k, o = kv[1], kv[2]
        local info = { "packs", tree.key, "core", k }
        if (INPUT[o.type] or k == "activeMarker") and not hidden(o, info) then
            set[OLD[k] or k] = true
        end
    end
    H.Hekili.settingsPageOff = nil
    return set
end

-- the page's keys: every field of its view tree, the header's Active and spyglass (not the page's own Advanced switch)
local function pageKeys(P, id)
    local tree = P.View(P.Context(id), P.Store(id))
    local set, fields = {}, {}
    local function walk(n)
        if n.action == "activate" then
            set.active = true
        elseif n.action == "open" then
            set.open = true
        elseif n.key then
            set[n.key] = true
            fields[n.key] = fields[n.key] or n -- the first view's (the running tab's) wins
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
    -- (lane SET-E) a spec with priority tabs: the page's keys are every tab's; the values and defaults checked are the
    -- running priority's tab (the one the page opens on), as the old page's are; a key only another tab shows is
    -- unset on a fresh profile and has no per-priority default today, so the same checks hold for it. ASSUMPTION: no
    -- key shown only by another tab has a per-priority default or saved value; if one gets it, check each tab's fields
    -- against that tab's priority instead (the store here is bound to the tab, the checks below read the running one)
    for _, t in ipairs(tree.tabs and tree.tabs.tabs or {}) do
        local ctx = P.Context(id)
        ctx.pick = t.name
        walk(P.View(
            ctx,
            P.Store(id, function()
                return ctx.tab
            end)
        ))
    end
    return set, fields, tree
end

local function sorted(set)
    local out = {}
    for k in pairs(set) do
        out[#out + 1] = k
    end
    table.sort(out)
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

-- (RESET-TIP-122) every tooltip of spec `id`'s page on every priority tab, Advanced on: hovers each widget the page
-- made. Returns the tooltip lines still holding a raw token, and how many lines were read.
local function hoverAll(H, id)
    local AceGUI = H.env.LibStub("AceGUI-3.0")
    local raw, lines, made = {}, 0, {}
    local function read(_, text)
        lines = lines + 1
        text = tostring(text)
        if text:find("{spell:", 1, true) or text:find("{item:", 1, true) then
            raw[#raw + 1] = text
        end
    end
    rawset(H.env.GameTooltip, "SetText", read)
    rawset(H.env.GameTooltip, "AddLine", read)
    local create = AceGUI.Create
    AceGUI.Create = function(self, kind)
        local w = create(self, kind)
        made[#made + 1] = w
        return w
    end
    H.Hekili.DB.profile.settingsAdvanced = true
    local tabs = H.ns.SettingsPage.Context(id).tabs
    for i = 0, #tabs do -- 0: the page as it opens
        local sp = H.Hekili.DB.profile.specs[id]
        H.ns.SettingsPage.picked[id] = i > 0 and { tab = tabs[i].name, running = sp.package } or nil
        made = {}
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(id)
        page:SetWidth(700)
        for _, w in ipairs(made) do
            local enter = w.frame and w.frame:GetScript("OnEnter")
            if enter then
                enter(w.frame)
            end
        end
        AceGUI:Release(page)
    end
    AceGUI.Create = create
    H.ns.SettingsPage.picked[id] = nil
    return raw, lines
end

describe("every specialization's settings page", function()
    for _, name in ipairs(addons.CONTENT) do
        local token = name:match("^Hekili_(%a+)$"):upper()
        if CLASSES[token] then
            it("shows every setting of the old page, with its value and default (" .. token .. ")", function()
                local H = boot(token)
                local P, R = H.ns.SettingsPage, H.Hekili.Engine.Registry
                local trees = supported(H)
                assert.is_true(#trees > 0)
                for _, tree in ipairs(trees) do
                    assert.is_true(tree.settingsPage, tree.key) -- the class pack declares it
                    local c = core(H, tree.key)
                    assert.are.equal("HekiliSettingsPage", c.args.settingsPage.dialogControl, tree.key)
                    assert.are.equal(tree.id, c.args.settingsPage.arg)
                    local before = oldKeys(H, tree)
                    local after, fields = pageKeys(P, tree.id)
                    assert.are.same(sorted(before), sorted(after), tree.key)
                    -- the same value as the old entry shows, the registration's default
                    local sp = H.Hekili.DB.profile.specs[tree.id]
                    for _, e in ipairs(R.Specs()[tree.id].settings) do
                        local f = fields[e.name]
                        if f then
                            assert.are.equal(e.info.get({ e.name }), f.value, tree.key .. " " .. e.name)
                            assert.are.equal(
                                H.Hekili.Engine.SettingDefault(e, H.ns.PackID(sp.package)),
                                f.default,
                                tree.key .. " " .. e.name
                            )
                        end
                    end
                    assert.are.equal(c.args.potion.get(), fields.potion.value, tree.key)
                    assert.are.equal(
                        c.args.enabled.get({ "packs", tree.key, "core", "enabled" }),
                        fields.disabled.value
                    )
                    -- the page shows: every old entry hidden; the kill switch: the page hidden, the old page back
                    for _, kv in ipairs(entries(c)) do
                        if kv[1] ~= "settingsPage" then
                            assert.is_true(
                                hidden(kv[2], { "packs", tree.key, "core", kv[1] }),
                                tree.key .. " " .. kv[1]
                            )
                        end
                    end
                    assert.is_false(c.args.settingsPage.hidden())
                    H.Hekili.settingsPageOff = true
                    assert.is_true(c.args.settingsPage.hidden())
                    H.Hekili.settingsPageOff = nil
                end
                assert.are.same({}, H.errors)
            end)

            it("shows no raw text token in any tooltip (" .. token .. ")", function()
                local H = boot(token)
                local raw = {}
                for _, tree in ipairs(supported(H)) do
                    local found, lines = hoverAll(H, tree.id)
                    assert.is_true(lines > 10, tree.key)
                    for _, text in ipairs(found) do
                        raw[#raw + 1] = tree.key .. ": " .. text
                    end
                end
                assert.are.same({}, raw)
                assert.are.same({}, H.errors)
            end)
        end
    end

    it("keeps a name's {spell:id} token as written: the kit resolves it, no %s is filled", function()
        local H = boot("WARRIOR")
        local A = H.Hekili.Class.abilities
        local token = "Maintain {spell:" .. A.thunder_clap.id .. "}"
        local e = H.ns.SettingEntry(100011, "maintain_thunder_clap")
        assert.are.equal(token, e.info.name) -- a plain string: nothing fills it
        local tree = H.ns.SettingsPage.View(H.ns.SettingsPage.Context(100011), H.ns.SettingsPage.Store(100011))
        local label
        for _, c in ipairs(tree.children) do
            for _, f in ipairs(c.children or {}) do
                if f.key == "maintain_thunder_clap" then
                    label = f.label
                end
            end
        end
        assert.are.equal(token, label) -- the page's icon + name, drawn by the kit from the token
        -- chat and the old page show the client's plain name (the headless client names a spell "Spell <id>")
        assert.are.equal("Maintain Spell " .. A.thunder_clap.id, H.Hekili:ResolveTokens(token, "plain"))
        assert.are.equal("{spell:0} and 42", H.Hekili:ResolveTokens("{spell:0} and 42", "plain"))
    end)

    it("hides a setting the old page hides: Desperate Prayer's threshold for a priest who is not a Dwarf", function()
        for race, shown in pairs({ Dwarf = true, Human = false }) do
            local H = boot("PRIEST", race)
            local P = H.ns.SettingsPage
            for _, tree in ipairs(supported(H)) do
                local keys = pageKeys(P, tree.id)
                assert.are.equal(shown, keys.desperate_prayer_health == true, race .. " " .. tree.key)
                assert.are.equal(shown, oldKeys(H, tree).desperate_prayer_health == true, race .. " " .. tree.key)
            end
        end
    end)
end)
