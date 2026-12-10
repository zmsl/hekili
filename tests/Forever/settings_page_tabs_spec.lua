-- tests/Forever/settings_page_tabs_spec.lua (lane SET-E, set-e-design.md, owner 2026-12-02): Survival's settings page
-- headless, on the real Hunter registrations and the three shipped Survival priorities. The context's tabs (the
-- drop-down's order, each priority's label, what its own text reads), the page's store bound to the shown tab (values
-- and defaults per priority id, the running priority untouched), the renderer's strip (a pick kept for the session
-- through a rebuild, given up when the running priority changes) and a single-priority spec with no strip.
local headless = require("Game.harness.headless")
local hw = require("Forever.helpers.hunter_world")

local SURV, TURRET, MELEE = "Survival (wowsims.com)", "Survival Turret (wowsims.com)", "Survival Melee (wowsims.com)"

local function boot()
    local H = headless.new({ character = hw.Survival.character(), pack = SURV })
    assert.are.same({}, H.loadErrors)
    H.Hekili:EmbedSpecOptions()
    H.Hekili:EmbedPackOptions()
    return H
end

local function treeOf(H, key)
    for _, t in ipairs(H.Hekili.Engine.Registry.Kit().trees) do
        if t.key == key then
            return t
        end
    end
end

-- the keys of the view's fields, shared (above the strip) and the tab's own (under it)
local function keys(tree)
    local above, below, past = {}, {}, false
    for i = 2, #tree.children do
        local n = tree.children[i]
        past = past or n.type == "tabs"
        for _, f in ipairs(n.children or {}) do
            if f.key then
                local t = past and below or above
                t[#t + 1] = f.key
            end
        end
    end
    table.sort(above)
    table.sort(below)
    return above, below
end

describe("Survival's priority tabs", function()
    local H, P, id
    before_each(function()
        H = boot()
        P = H.ns.SettingsPage
        id = treeOf(H, "survival").id
        P.Store(id).set("package", SURV)
    end)

    it("has one tab per Survival priority, in the drop-down's order, reading each priority's own text", function()
        local ctx = P.Context(id)
        local names, labels = {}, {}
        for i, t in ipairs(ctx.tabs) do
            names[i], labels[i] = t.name, t.label
        end
        assert.are.same({ SURV, MELEE, TURRET }, names) -- sorted, as the Priority drop-down; no "(none)"
        assert.are.same(names, labels) -- enUS: each priority's label (Registry.PackLabel), whole
        local melee = ctx.tabs[2].reads
        assert.is_true(melee.use_summon_hawk)
        assert.is_nil(melee.use_aimed_shot)
        assert.is_true(ctx.tabs[3].reads.use_sniper_shot)
        assert.is_nil(ctx.tabs[1].reads.use_sniper_shot)
        assert.are.same({}, H.errors)
    end)

    it("shows the shared settings above the strip and the shown priority's own under it", function()
        local tree = P.View(P.Context(id), P.Store(id))
        local strip = tree.tabs
        assert.is_table(strip)
        assert.is_true(strip.tabs[1].selected and strip.tabs[1].marked) -- the running priority's tab
        local above, below = keys(tree)
        assert.are.same({
            "deterrence_health",
            "healing_potion_health",
            "healthstone_health",
            "potion",
            "use_defensive_items_health",
        }, above)
        assert.are.same(
            { "rapid_fire_at_pull", "use_aimed_shot", "use_arcane_shot", "use_multi_shot", "use_summon_hawk" },
            below
        )
        local ctx = P.Context(id)
        ctx.pick = MELEE
        local _, melee = keys(P.View(
            ctx,
            P.Store(id, function()
                return ctx.tab
            end)
        ))
        assert.are.same({ "use_summon_hawk" }, melee)
        assert.are.same({}, H.errors)
    end)

    it(
        "binds a tab's fields to its priority: its own default, its own saved value, the running one untouched",
        function()
            local R, E = H.Hekili.Engine.Registry, H.Hekili.Engine
            local sp = H.Hekili.DB.profile.specs[id]
            local melee = P.Store(id, function()
                return MELEE
            end)
            local running = P.Store(id)
            assert.is_true(melee.default("use_summon_hawk")) -- Melee's own default (its registration's `defaults`)
            assert.is_false(running.default("use_summon_hawk"))
            local turret = P.Store(id, function()
                return TURRET
            end)
            turret.set("use_summon_hawk", true) -- differs from the running one's false: a leak would show (review M-5)
            assert.is_true(turret.get("use_summon_hawk"))
            assert.is_false(running.get("use_summon_hawk"))
            assert.is_false(E.effective.use_summon_hawk)
            melee.set("use_summon_hawk", false)
            assert.is_false(sp.packSettings[H.ns.PackID(MELEE)].use_summon_hawk) -- saved under Melee's id
            assert.is_false(melee.get("use_summon_hawk"))
            assert.is_false(running.get("use_summon_hawk")) -- Survival's: still its default
            assert.is_nil(rawget(sp.packSettings[H.ns.PackID(SURV)] or {}, "use_summon_hawk"))
            assert.is_false(E.effective.use_summon_hawk) -- the running priority's effective value
            melee.reset({ "use_summon_hawk" })
            assert.is_true(melee.get("use_summon_hawk"))
            -- a shared setting is the spec's on every tab
            melee.set("deterrence_health", 40)
            assert.are.equal(40, running.get("deterrence_health"))
            assert.is_table(R.Specs()[id])
            assert.are.same({}, H.errors)
        end
    )

    it(
        "renders the strip; a pick shows that tab through a rebuild, a priority change goes back to the running one",
        function()
            local AceGUI = H.env.LibStub("AceGUI-3.0")
            local page = AceGUI:Create("HekiliSettingsPage")
            page:SetCustomData(id)
            page:SetWidth(700)
            local strip
            for _, c in ipairs(page.children) do
                if c.type == "HekiliKitTabs" then
                    strip = c
                end
            end
            assert.is_table(strip)
            assert.are.equal(3, #strip.tabs)
            assert.is_true(strip.tabs[1].selected)
            strip:Fire("OnTabSelected", 2) -- Melee
            AceGUI:Release(page)
            page = AceGUI:Create("HekiliSettingsPage") -- the window's rebuild (NotifyChange) renders the page again
            page:SetCustomData(id)
            page:SetWidth(700)
            assert.are.equal(MELEE, page.ctx.tab)
            local hawk
            for _, f in ipairs(page.fields) do
                if f.node.key == "use_summon_hawk" then
                    hawk = f.node
                end
            end
            assert.is_true(hawk.value) -- Melee's default
            -- the running priority changes (the header's drop-down): the page opens on the new running tab
            for _, f in ipairs(page.fields) do
                if f.node.key == "package" then
                    f.widget:Fire("OnValueChanged", TURRET)
                end
            end
            AceGUI:Release(page)
            page = AceGUI:Create("HekiliSettingsPage")
            page:SetCustomData(id)
            page:SetWidth(700)
            assert.are.equal(TURRET, page.ctx.tab)
            AceGUI:Release(page)
            assert.are.same({}, H.errors)
        end
    )

    it("opens on the running priority after a change made while the page was closed (review I-1)", function()
        local AceGUI = H.env.LibStub("AceGUI-3.0")
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(id)
        page:SetWidth(700)
        for _, c in ipairs(page.children) do
            if c.type == "HekiliKitTabs" then
                c:Fire("OnTabSelected", 2) -- Melee
            end
        end
        AceGUI:Release(page)
        P.Store(id).set("package", TURRET) -- the minimap menu, /hekili set: no page open
        page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(id)
        page:SetWidth(700)
        assert.are.equal(TURRET, page.ctx.tab)
        AceGUI:Release(page)
        assert.are.same({}, H.errors)
    end)

    it("drops a pick when the running priority changes under an open page (refresh, review I-1)", function()
        local AceGUI = H.env.LibStub("AceGUI-3.0")
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(id)
        page:SetWidth(700)
        for _, c in ipairs(page.children) do
            if c.type == "HekiliKitTabs" then
                c:Fire("OnTabSelected", 2)
            end
        end
        assert.are.equal(MELEE, P.picked[id].tab)
        H.Hekili.DB.profile.specs[id].package = TURRET -- elsewhere
        H.Hekili:SettingsChanged()
        assert.is_nil(P.picked[id])
        AceGUI:Release(page)
        assert.are.same({}, H.errors)
    end)

    it("draws no strip on a spec with one priority (Beast Mastery)", function()
        local bm = treeOf(H, "beast_mastery").id
        local tree = P.View(P.Context(bm), P.Store(bm))
        assert.is_nil(tree.tabs)
        assert.are.same({}, H.errors)
    end)
end)
