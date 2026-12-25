-- tests/Forever/settings_page_feral_spec.lua (settings lane C, ui-kit-review.md 5 lane C and "Testing"): Feral's
-- Specialization Settings page, headless: the cards from Feral's real registrations, the page's store over the
-- settings store (a common value in sp.settings, a per-priority one under the selected priority's id; reset unsets),
-- the renderer (a change updates its field in place, a card's Reset, a change made elsewhere), the text
-- rule, and the host: one AceConfig description leaf on Feral's tab only, drawn by AceConfigDialog, with the hidden
-- kill switch bringing the old page back.
local headless = require("Game.harness.headless")
local dlw = require("Forever.helpers.druid_loop_world")
local focus = require("Forever.helpers.editbox_focus")

local FERAL = 100112

local function feral()
    local H = headless.new({ character = dlw.Feral.character(), pack = "Feral (wowsims.com)" })
    assert.are.same({}, H.loadErrors)
    H.Hekili:EmbedSpecOptions() -- the spec nodes, then the priorities under them (RefreshOptions's order)
    H.Hekili:EmbedPackOptions()
    return H
end

-- every AceGUI widget under `w`, depth first
local function widgets(w, out)
    out = out or {}
    out[#out + 1] = w
    for _, c in ipairs(w.children or {}) do
        widgets(c, out)
    end
    return out
end

local function field(page, key)
    for _, f in ipairs(page.fields) do
        if f.node.key == key then
            return f.widget, f.node
        end
    end
end

local function liveCount(K)
    local n = 0
    for _, v in pairs(K.live) do
        n = n + v
    end
    return n
end

describe("Feral's settings page (headless)", function()
    local H, P, AceGUI, saved
    before_each(function()
        H = feral()
        P = H.ns.SettingsPage
        AceGUI = H.env.LibStub("AceGUI-3.0")
        saved = H.Hekili.DB.profile.specs[FERAL].settings -- the common layer (health thresholds)
    end)
    -- the selected priority's own layer (per-priority settings such as `behind`): sp.packSettings[<its id>]
    local function own()
        local sp = H.Hekili.DB.profile.specs[FERAL]
        local ps = rawget(sp, "packSettings") or {}
        sp.packSettings = ps
        local id = H.ns.PackID(sp.package)
        ps[id] = ps[id] or {}
        return ps[id]
    end

    it("scans Feral's built-in priority, Bear Form import included (SET-E review M-5)", function()
        local tabs = P.Context(FERAL).tabs
        local reads
        for _, t in ipairs(tabs) do
            if t.name == "Feral (wowsims.com)" then
                reads = t.reads
            end
        end
        assert.is_true(reads.maintain_demoralizing_roar)
    end)

    it("builds the cards from Feral's registrations: Consumables, Feral's own, the Bear Form section", function()
        local tree = P.View(P.Context(FERAL), P.Store(FERAL))
        local t = {}
        for i = 2, #tree.children do
            local c, keys = tree.children[i], {}
            for j, f in ipairs(c.children) do
                keys[j] = (f.key or "-") .. ":" .. f.type -- "-": the divider before a card's advanced settings
            end
            t[#t + 1] = { c.id, keys }
        end
        -- the advanced-only cards (SET-D) are in the tree, hidden while Advanced is off (KIT-FIX: shown in place)
        assert.are.same({
            { "feral/consumables", { "potion:choice", "healthstone_health:slider", "healing_potion_health:slider" } },
            -- owner 2026-12-02: the bleed-immune toggle beside Always Behind (no card of its own)
            {
                "feral/preferences",
                {
                    "use_defensive_items_health:slider",
                    "behind:toggle",
                    "bleed_immune:toggle",
                    "barkskin_cat_health:slider",
                },
            },
            {
                "feral/section/rip_target_cp",
                { "rip_target_cp:slider", "rip_preferred_cp:slider", "rip_min_fight_left:slider" },
            },
            { "feral/section/rake_min_fight_left", { "rake_min_fight_left:slider" } },
            {
                "feral/section/bite_min_cp",
                {
                    "bite_min_cp:slider",
                    "bite_min_cp_blood_frenzy:slider",
                    "bite_min_rip_remains:slider",
                    "bite_min_rip_remains_blood_frenzy:slider",
                    "bite_fight_end_cp:slider",
                    "bleed_immune_bite_cp:slider",
                },
            },
            {
                "feral/section/bite_energy",
                {
                    "bite_energy:slider",
                    "bite_energy_blood_frenzy_1:slider",
                    "bite_energy_blood_frenzy_2:slider",
                    "bite_energy_reduced:slider",
                    "bite_energy_clearcasting:slider",
                    "bleed_immune_bite_energy:slider",
                },
            },
            {
                "feral/section/builder_energy",
                {
                    "builder_energy:slider",
                    "builder_energy_ferocity:slider",
                    "builder_energy_howling:slider",
                    "builder_pool_cp:slider",
                },
            },
            {
                "feral/section/short_fight_rip_remains",
                { "short_fight_rip_remains:slider", "short_fight_length:slider" },
            },
            {
                "feral/section/shifting_power_energy",
                {
                    "shifting_power_energy:slider",
                    "howling_shifting_power_energy:slider",
                },
            },
            { "feral/section/low_mana", { "low_mana:slider", "mana_cooldown_min_fight_left:slider" } },
            {
                "feral/section/bleed_immune_swipe_rage", -- the card's first registration (advanced: after the divider)
                {
                    "maintain_demoralizing_roar:toggle",
                    "barkskin_health:slider",
                    "frenzied_regeneration_health:slider",
                    "-:divider",
                    "bleed_immune_swipe_rage:slider",
                },
            },
        }, t)
        for i = 4, 11 do
            assert.is_true(tree.children[i].advancedOnly, tree.children[i].id)
        end
        -- after the Defensive Item Threshold (TRK-3), Always Behind and the bleed-immune toggle
        local bark = tree.children[3].children[4]
        assert.are.equal("{spell:22812}", bark.label:sub(1, 13)) -- the spell's icon + name (the kit's token)
        assert.are.equal("|cffffd100Default:|r 50\nIn APL: settings.barkskin_cat_health", bark.footer)
        assert.are.equal("Feral Preferences", tree.children[3].title)
    end)

    -- SET-D review M3: with advanced on, Feral's own generated cards come before the Bear Form card, and Maul minimum
    -- rage (read only by the Bear Form lines Feral imports) sits in that card, not a card of its own
    it("with advanced on: Feral's own cards, then Bear Form", function()
        local ctx = P.Context(FERAL)
        ctx.advanced = true
        local cards = P.Filter(P.Group(P.Scope(P.Collect(ctx.entries, ctx), ctx), ctx), ctx)
        local t = {}
        for i, c in ipairs(cards) do
            local keys = {}
            for j, f in ipairs(c.fields) do
                keys[j] = f.key or "-" -- "-": the divider before a card's advanced settings (KIT-FIX)
            end
            t[i] = { c.title, table.concat(keys, " ") }
        end
        assert.are.same({
            { "Consumables", "potion healthstone_health healing_potion_health" },
            { "Feral Preferences", "use_defensive_items_health behind bleed_immune barkskin_cat_health" },
            { "{spell:1079}", "rip_target_cp rip_preferred_cp rip_min_fight_left" },
            { "{spell:1822}", "rake_min_fight_left" },
            {
                "{spell:1328618} Timing",
                "bite_min_cp bite_min_cp_blood_frenzy bite_min_rip_remains bite_min_rip_remains_blood_frenzy bite_fight_end_cp"
                    .. " bleed_immune_bite_cp",
            },
            {
                "{spell:1328618} Energy",
                "bite_energy bite_energy_blood_frenzy_1 bite_energy_blood_frenzy_2 bite_energy_reduced"
                    .. " bite_energy_clearcasting bleed_immune_bite_energy",
            },
            { "Builders and pooling", "builder_energy builder_energy_ferocity builder_energy_howling builder_pool_cp" },
            { "Short fights", "short_fight_rip_remains short_fight_length" },
            {
                "Energy cooldowns",
                "shifting_power_energy howling_shifting_power_energy",
            },
            { "{spell:29166}", "low_mana mana_cooldown_min_fight_left" },
            {
                "{spell:5487} (Guardian)",
                "maintain_demoralizing_roar barkskin_health frenzied_regeneration_health - bleed_immune_swipe_rage",
            },
        }, t)
    end)

    it("reads and writes through the settings store; reset unsets; defaults are the selected priority's", function()
        local st = P.Store(FERAL)
        local def = H.ns.VirtualStateInternal.def
        assert.are.equal(50, st.get("barkskin_cat_health"))
        assert.are.equal(50, st.default("barkskin_cat_health"))
        st.set("barkskin_cat_health", 35)
        assert.are.equal(35, saved.barkskin_cat_health)
        assert.are.equal(35, def.settings.barkskin_cat_health) -- the belief's copy followed (SettingsChanged)
        st.set("behind", true)
        assert.is_true(own().behind) -- per priority, under its id
        st.reset({ "barkskin_cat_health", "behind" })
        assert.is_nil(saved.barkskin_cat_health) -- unset: the default is never stored
        assert.is_nil(own().behind)
        assert.are.equal(50, st.get("barkskin_cat_health"))
        assert.is_false(st.get("behind"))
        assert.are.equal(50, def.settings.barkskin_cat_health)
        -- a per-priority default is keyed by the selected priority's id (R3-M3), never its display name
        local entry = H.ns.SettingEntry(FERAL, "behind")
        entry.defaults = { ["Feral (wowsims.com)"] = true }
        assert.is_false(st.default("behind"))
        entry.defaults = { [H.ns.PackID("Feral (wowsims.com)")] = true }
        assert.is_true(st.default("behind"))
        assert.is_true(st.get("behind"))
        entry.defaults = nil
        -- the spec options: the potion, the priority, Disable (the inverse of `enabled`)
        assert.are.equal("default", st.get("potion"))
        assert.are.equal("default", st.default("potion"))
        assert.are.equal("Feral (wowsims.com)", st.get("package"))
        assert.is_nil(st.default("package"))
        assert.is_false(st.get("disabled"))
        st.set("disabled", true)
        assert.is_false(H.Hekili.DB.profile.specs[FERAL].enabled)
        assert.is_true(st.get("disabled"))
        st.set("disabled", false)
        assert.is_true(H.Hekili.DB.profile.specs[FERAL].enabled)
    end)

    it("renders the page; a change updates its field in place, the card's Reset puts the defaults back", function()
        local K = H.ns.UIKit
        local live0 = liveCount(K)
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        page:SetWidth(700)
        assert.is_true(page.frame.height > 0)
        local kinds = {} -- the header band, eleven cards (eight advanced-only, hidden: SET-D); no footer row
        for i, c in ipairs(page.children) do
            kinds[i] = c.type .. (c.kitHidden and " hidden" or "")
        end
        local kc, kh = "HekiliKitCard", "HekiliKitCard hidden"
        assert.are.same({ "HekiliSpecHeader", kc, kc, kh, kh, kh, kh, kh, kh, kh, kh, kc }, kinds)
        local head = page.children[1]
        assert.are.same({ "Active", "Disable" }, { head.left[1].rawLabel, head.left[2].rawLabel })
        assert.are.same(
            { "HekiliKitToggle", "HekiliKitToggle", "HekiliKitChoice", "HekiliKitIcon", "HekiliKitToggle" },
            {
                head.left[1].type,
                head.left[2].type,
                head.rows[1].children[1].type,
                head.rows[1].children[2].type,
                head.rows[2].children[1].type,
            }
        )
        assert.are.equal("communities-icon-searchmagnifyingglass", head.rows[1].children[2].atlas) -- the old spyglass
        -- the band: the page's full width, above the first card, a bottom border only; no footer after the cards
        assert.are.equal(page.frame.width, head.frame.width)
        assert.is_false(head.style.border)
        assert.are.equal("bottom", head.borderSides)
        assert.are.equal("HekiliKitCard", page.children[2].type)
        assert.are.equal("HekiliKitCard", page.children[#page.children].type)
        assert.is_nil(page.style.maxWidth) -- the cards fill the window (owner 11-30)
        -- the card's short names on the real registrations (ns.shortNames found them): no form, no brackets
        local cat, bear = field(page, "barkskin_cat_health"), field(page, "barkskin_health")
        assert.are.equal(cat.rawLabel, bear.rawLabel)
        assert.is_nil(cat.rawLabel:find("(", 1, true))
        assert.is_truthy(cat.rawLabel:find("Threshold", 1, true))
        for k, id in pairs({ healthstone_health = 5509, healing_potion_health = 929 }) do
            local l = field(page, k).rawLabel
            assert.are.equal("{item:" .. id .. "} Threshold", l) -- the item token: as a spell's (review m2)
        end
        local r = page.cards[1].reset
        assert.are.same({ "HekiliKitIcon", "UI-RefreshButton" }, { r.type, r.atlas }) -- the old pages' reload icon
        -- the reset and the header's spyglass are the addon's one icon button (owner 12-24)
        for _, icon in ipairs({ r, page.children[1].rows[1].children[2] }) do
            assert.are.same({ true, 24 }, { icon.boxed, icon.hit }, icon.atlas)
        end
        assert.are.equal("Reset Consumables to defaults", page.cards[1].node.reset)
        local w = field(page, "barkskin_cat_health")
        local card = page.children[3]
        local reset = page.cards[2].reset
        local layouts, relayout = 0, page.Relayout -- the page's whole-tree layouts
        page.Relayout = function(...)
            layouts = layouts + 1
            return relayout(...)
        end
        assert.is_nil(w.changedText)
        assert.is_true(reset.disabled)
        w:Fire("OnValueChanged", 30)
        assert.are.equal(1, layouts) -- one refresh, one layout (not one per field, not again from the hook)
        assert.are.equal(30, saved.barkskin_cat_health)
        assert.are.equal("|cffffd100Default:|r 50", w.changedText) -- the changed marker, the default shown
        assert.is_false(reset.disabled)
        assert.are.equal(card, page.children[3]) -- updated in place: the same widgets
        assert.are.equal(w, field(page, "barkskin_cat_health"))
        local behind = field(page, "behind")
        behind:Fire("OnValueChanged", true)
        layouts = 0
        reset:Fire("OnClick") -- two keys back to their defaults: one layout
        assert.are.equal(1, layouts)
        assert.is_nil(saved.barkskin_cat_health)
        assert.is_nil(own().behind)
        assert.are.equal(50, w:GetValue())
        assert.is_nil(w.changedText)
        assert.is_true(reset.disabled)
        -- a change made elsewhere (/hekili set spec writes and calls SettingsChanged) shows on the open page
        own().behind = true
        layouts = 0
        H.Hekili:SettingsChanged()
        assert.are.equal(1, layouts)
        assert.is_true(behind:GetValue())
        assert.is_not_nil(behind.changedText)
        assert.is_false(reset.disabled)
        page.Relayout = relayout
        AceGUI:Release(page)
        assert.are.equal(live0, liveCount(K)) -- everything went back to its pool
        own().behind = nil
        H.Hekili:SettingsChanged() -- a released page is not refreshed
        assert.are.same({}, H.errors)
    end)

    -- (RESET-TIP-122) a card titled by a spell token: its reset icon's tooltip names the spell, not the code
    it("a card's reset tooltip shows the spell's name, not its token", function()
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        page:SetWidth(700)
        local shown
        rawset(H.env.GameTooltip, "SetText", function(_, text)
            shown = text
        end)
        local seen = 0
        for _, c in ipairs(page.cards) do
            if c.node.title == "{spell:1079}" then
                c.reset.frame:GetScript("OnEnter")(c.reset.frame)
                assert.are.equal("Reset " .. H.ns.UIKit.Resolve("{spell:1079}") .. " to defaults", shown)
                assert.is_truthy(shown:find("Spell 1079", 1, true))
                assert.is_nil(shown:find("{spell:", 1, true))
                seen = seen + 1
            end
        end
        assert.are.equal(1, seen)
        AceGUI:Release(page)
        assert.are.same({}, H.errors)
    end)

    -- (L2457) a number typed in a row's value box is stored when the box is left, not only on Enter
    it("stores a slider row's typed number when its box is left, and nothing when the page rebuilds", function()
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        page:SetWidth(700)
        local f = focus(field(page, "short_fight_length").box)
        f.type("45")
        f.leave()
        assert.are.equal(45, own().short_fight_length)
        f.type("50")
        page.frame.Hide = f.leave -- a rebuild: the released page's frame hides, dropping the focus
        AceGUI:Release(page)
        page.frame.Hide = nil
        assert.are.equal(45, own().short_fight_length)
        own().short_fight_length = nil
        assert.are.same({}, H.errors)
    end)

    -- (owner 11-30, in-game screenshot: "60secon", "53energ", "Default (60seconds)") the box holds the number only; the
    -- tooltip names the unit on its own line, a power by the client's GlobalStrings name; the default line is spaced
    it("shows a slider's number alone, its unit on the tooltip's own line, the client's power name", function()
        H.env.ENERGY = "Energie" -- the client's power token string (a German client's)
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        page:SetWidth(700)
        local len, pow = field(page, "short_fight_length"), field(page, "shifting_power_energy")
        assert.are.equal("60", len:Display(len:GetValue()))
        assert.are.equal("53", pow:Display(pow:GetValue()))
        assert.are.equal("A fight this long or shorter counts as a short fight.\nEntered in seconds.", len.tipText)
        assert.are.equal("|cffffd100Default:|r 60 seconds", H.Plural(len.tipFooter:match("^[^\n]*"))) -- as the client draws it
        -- (SET-G L) a count's amount takes the client's plural code: "1 combo point", "5 combo points"
        local _, points = H.ns.SettingsPage.Unit("combo_points", {})
        assert.are.equal("1 combo point", H.Plural(points:format(1)))
        assert.are.equal("5 combo points", H.Plural(points:format(5)))
        local _, secs = H.ns.SettingsPage.Unit("seconds", {})
        assert.are.equal("1 second", H.Plural(secs:format(1)))
        -- (SET-G final review m3) the default line's amount stands outside any colour code, so the number the client's
        -- plural rule reads is the real one: a default of 1 reads singular (the fake does not skip colour codes)
        assert.are.equal(
            "|cffffd100Default:|r 1 combo point",
            H.Plural(string.format(H.ns.L["|cffffd100Default:|r %s"], points:format(1)))
        )
        assert.are.equal("{spell:1322605} is used at or below this energy.\nEntered in Energie.", pow.tipText)
        assert.are.equal("|cffffd100Default:|r 53 Energie\nIn APL: settings.shifting_power_energy", pow.tipFooter)
        len:CommitText("45")
        assert.are.equal(45, len:GetValue())
        AceGUI:Release(page)
        H.env.ENERGY = nil -- no client string: the kind's key
        page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        page:SetWidth(700)
        assert.are.equal(
            "|cffffd100Default:|r 53 energy\nIn APL: settings.shifting_power_energy",
            field(page, "shifting_power_energy").tipFooter
        )
        AceGUI:Release(page)
        assert.are.same({}, H.errors)
    end)

    it("with no priority, a field is disabled exactly where the store refuses its write (S9-1)", function()
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        page:SetWidth(700)
        local sp, E = H.Hekili.DB.profile.specs[FERAL], H.Hekili.Engine
        local function check(none)
            for _, f in ipairs(page.fields) do
                local entry = H.ns.SettingEntry(FERAL, f.node.key)
                local refused = entry and not E.SetSetting(sp, entry, H.ns.PackID(sp.package), entry.default) or false
                assert.are.equal(none and refused, f.widget.disabled, f.node.key)
                if entry then
                    E.SetSetting(sp, entry, H.ns.PackID(sp.package), nil)
                end
            end
        end
        check(false)
        assert.is_false(field(page, "behind").disabled)
        sp.package = "(none)" -- picked elsewhere (the minimap menu): the open page follows without a rebuild
        H.Hekili:SettingsChanged()
        check(true)
        assert.is_true(field(page, "behind").disabled)
        assert.is_false(field(page, "barkskin_cat_health").disabled) -- common: saved per spec
        assert.is_false(field(page, "potion").disabled)
        assert.is_false(field(page, "package").disabled)
        assert.is_false(field(page, "disabled").disabled)
        assert.is_truthy(
            field(page, "behind").tipFooter:find(H.ns.L["Select a priority to change this setting."], 1, true)
        )
        sp.package = "Gone" -- a deleted priority: PackID nil, so the store refuses as for "(none)"
        H.Hekili:SettingsChanged()
        check(true)
        assert.is_true(field(page, "behind").disabled)
        sp.package = "Feral (wowsims.com)"
        H.Hekili:SettingsChanged()
        check(false)
        AceGUI:Release(page)
        assert.are.same({}, H.errors)
    end)

    it("Consumables: Reset writes only the changed fields; the potion goes back; Disable writes `enabled`", function()
        local R = H.Hekili.Engine.Registry
        R.PotionList().test_potion = "Test Potion" -- headless lists only "default"
        local sp = H.Hekili.DB.profile.specs[FERAL]
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        page:SetWidth(700)
        local reset = page.cards[1].reset
        local stone = field(page, "healthstone_health")
        local def = page.store.default("healthstone_health")
        assert.is_nil(rawget(sp, "potion")) -- never picked
        stone:Fire("OnValueChanged", def - 10)
        assert.is_false(reset.disabled)
        reset:Fire("OnClick")
        assert.is_nil(saved.healthstone_health) -- unset: back to the default
        assert.are.equal(def, stone:GetValue())
        assert.is_nil(rawget(sp, "potion")) -- not changed, not written
        assert.is_true(reset.disabled)
        local potion = field(page, "potion")
        potion:Fire("OnValueChanged", "test_potion")
        assert.are.equal("test_potion", sp.potion)
        assert.is_not_nil(potion.changedText)
        assert.is_false(reset.disabled)
        reset:Fire("OnClick")
        assert.is_nil(rawget(sp, "potion")) -- unset: back to the default
        assert.are.equal("default", potion:GetValue())
        assert.is_nil(potion.changedText)
        assert.is_true(reset.disabled)
        -- Disable: the stored `enabled` is its inverse
        local disable = field(page, "disabled")
        disable:Fire("OnValueChanged", true)
        assert.is_false(sp.enabled)
        assert.is_true(disable:GetValue())
        disable:Fire("OnValueChanged", false)
        assert.is_true(sp.enabled)
        AceGUI:Release(page)
        assert.are.same({}, H.errors)
    end)

    it("keeps following outside changes after its own write raised; the error is reported", function()
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        page:SetWidth(700)
        local set = page.store.set
        page.store.set = function()
            error("store refused")
        end
        field(page, "barkskin_cat_health"):Fire("OnValueChanged", 30)
        assert.are.equal(1, #H.errors)
        assert.is_truthy(H.errors[1]:find("store refused", 1, true))
        assert.is_nil(page.writing)
        page.store.set = set
        own().behind = true -- a change made elsewhere still shows
        H.Hekili:SettingsChanged()
        assert.is_true(field(page, "behind"):GetValue())
        AceGUI:Release(page)
        own().behind = nil
    end)

    -- owner 2026-11-30 (b): the active spec's box is ticked and greyed (no unticking); another spec's is an empty box
    -- whose tick activates that spec
    it("shows Active empty while another specialization is active; ticking it activates Feral and greys it", function()
        local GREYED = "To switch, tick Active on another specialization's page."
        local function open()
            local page = AceGUI:Create("HekiliSettingsPage")
            page:SetCustomData(FERAL)
            page:SetWidth(700)
            return page, page.children[1].left[1]
        end
        local function tick(box)
            box:SetValue(true) -- the click ticks the box, then reports it
            box:Fire("OnValueChanged", true)
        end
        assert.is_truthy(H.Hekili:SetSpecChoice("guardian"))
        H.Hekili:SpecializationChanged()
        assert.are_not.equal(FERAL, H.Hekili.State.spec.id)
        local page, active = open()
        assert.are.equal("HekiliKitToggle", active.type)
        assert.are.equal("Active", active.rawLabel)
        assert.is_false(active:GetValue())
        assert.is_falsy(active.disabled)
        assert.is_truthy(active.tipText:find("Feral", 1, true)) -- names the spec
        tick(active)
        H.Hekili:SpecializationChanged()
        assert.are.equal(FERAL, H.Hekili.State.spec.id)
        assert.is_true(active:GetValue())
        assert.is_true(active.disabled) -- greyed at once: it cannot be unticked
        assert.are.equal(GREYED, active.tipText)
        AceGUI:Release(page)
        -- a fresh page while Feral is active: ticked and greyed
        page, active = open()
        assert.is_true(active:GetValue())
        assert.is_true(active.disabled)
        assert.are.equal(GREYED, active.tipText)
        AceGUI:Release(page)
        -- the switch refused (no spec profile: SetSpecChoice returns nil): the box does not claim Active
        assert.is_truthy(H.Hekili:SetSpecChoice("guardian"))
        H.Hekili:SpecializationChanged()
        page, active = open()
        local choose = H.Hekili.SetSpecChoice
        H.Hekili.SetSpecChoice = function() end
        tick(active)
        H.Hekili.SetSpecChoice = choose
        assert.is_false(active:GetValue())
        assert.is_falsy(active.disabled)
        AceGUI:Release(page)
        assert.are.same({}, H.errors)
    end)

    it("the header band at the narrowest tested width (300): under the page's width, nothing truncates", function()
        H.FontMetrics(7, 14)
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        page:SetWidth(300)
        local head = page.children[1]
        assert.are.equal("HekiliSpecHeader", head.type)
        assert.are.equal(page.frame.width, head.frame.width)
        assert.is_true(head.geometry.stacked) -- the right column went under the left one
        assert.are.equal("Feral", head.titleFs:GetText())
        assert.is_false(head.titleFs:IsTruncated())
        for _, fs in ipairs(head.rowLabels) do
            if fs:GetText() ~= "" then
                assert.is_false(fs:IsTruncated(), fs:GetText())
            end
        end
        for _, kid in ipairs({ head.left[1], head.left[2], head.rows[2].children[1] }) do
            assert.is_false(kid.label:IsTruncated(), kid.rawLabel)
        end
        assert.is_true(head.frame.height > 0)
        assert.are.same({}, H.errors)
        AceGUI:Release(page)
    end)

    it(
        "the priority drop-down shows its longest entry whole at 700, and its tooltip keeps the title (I2, I3)",
        function()
            H.FontMetrics(7, 14)
            local page = AceGUI:Create("HekiliSettingsPage")
            page:SetCustomData(FERAL)
            page:SetWidth(700)
            local choice = page.children[1].rows[1].children[1]
            assert.are.equal("HekiliKitChoice", choice.type)
            local longest = 0
            for _, text in pairs(choice.shownList) do
                longest = math.max(longest, H.ns.UIKit.TextWidth(text, "GameFontHighlightSmall"))
            end
            assert.is_true(longest > 120)
            assert.is_true(choice.frame.width >= longest + 36) -- the drop-down's text area is 36 narrower than it
            -- the tooltip: "Priority" is its white first line again, then the explanation
            local first
            rawset(H.env.GameTooltip, "SetText", function(_, text)
                first = text
            end)
            choice:ShowTooltip()
            assert.are.equal("Priority", first)
            assert.is_true(choice:Bare())
            AceGUI:Release(page)
        end
    )

    it("the Advanced switch: disabled while Feral has none; shows and hides advanced fields in place", function()
        local spec = H.Hekili.Engine.Registry.Specs()[FERAL]
        local was = {} -- SET-D gave Feral advanced settings: take them off for the "none" case, then put them back
        local function restore()
            for e, v in pairs(was) do
                e.advanced = v
            end
        end
        finally(restore) -- even when an assertion below fails (stage 13 N4)
        for _, e in ipairs(spec.settings) do
            was[e] = e.advanced
            e.advanced = nil
        end
        local page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        page:SetWidth(700)
        local adv = page.children[1].rows[2].children[1]
        assert.are.equal("Show advanced settings", adv.rawLabel)
        assert.is_true(adv.disabled) -- no advanced setting
        assert.are.equal("This specialization has no advanced settings yet.", adv.tipText)
        AceGUI:Release(page)
        restore()
        -- two advanced settings: one on Feral's own card, one alone in a section (a card of advanced ones only)
        spec:RegisterSetting("kit_fix_fine", 3, {
            type = "range",
            min = 1,
            max = 5,
            step = 1,
            name = "Fine Tune",
            desc = "tip",
            advanced = true,
        })
        spec:RegisterSetting("kit_fix_deep", false, {
            type = "toggle",
            name = "Deep Option",
            desc = "tip",
            advanced = true,
            section = { name = "Deep Section", desc = "" },
        })
        page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        page:SetWidth(700)
        adv = page.children[1].rows[2].children[1]
        assert.is_false(adv.disabled)
        assert.is_false(adv:GetValue())
        local fine = field(page, "kit_fix_fine")
        local own = fine.parent
        local divider
        for _, c in ipairs(own.children) do
            if c.type == "HekiliKitDivider" then
                divider = c
            end
        end
        local deepCard = field(page, "kit_fix_deep").parent
        assert.is_true(fine.kitHidden and divider.kitHidden and deepCard.kitHidden) -- off: hidden
        assert.is_true(fine.advanced) -- orange name, cog, edge (the field's advanced look)
        local h, layouts, relayout = page.frame.height, 0, page.Relayout
        page.Relayout = function(...)
            layouts = layouts + 1
            return relayout(...)
        end
        local cards = #page.children
        adv:Fire("OnValueChanged", true)
        assert.are.equal(1, layouts) -- one layout, nothing rebuilt
        assert.are.equal(cards, #page.children)
        assert.are.equal(own, fine.parent)
        assert.is_nil(fine.kitHidden or divider.kitHidden or deepCard.kitHidden)
        assert.is_true(page.frame.height > h)
        assert.is_true(H.Hekili.DB.profile.settingsAdvanced) -- saved per profile
        adv:Fire("OnValueChanged", false)
        assert.is_true(fine.kitHidden and deepCard.kitHidden)
        assert.are.equal(h, page.frame.height)
        page.Relayout = relayout
        -- a hidden advanced change is not the card's to reset: Reset neither lights for it nor writes it
        local card
        for _, c in ipairs(page.cards) do
            if c.node.id == own.kitId or c.node.children[2] and c.node.children[2].key == "behind" then
                card = c
            end
        end
        adv:Fire("OnValueChanged", true)
        fine:Fire("OnValueChanged", 5)
        assert.is_false(card.reset.disabled)
        adv:Fire("OnValueChanged", false)
        assert.is_true(card.reset.disabled)
        card.reset:Fire("OnClick")
        assert.are.equal(5, page.store.get("kit_fix_fine"))
        AceGUI:Release(page)
        -- the same saved value on a fresh page with Advanced off: its card starts unchanged (P.Bind, no refresh yet)
        page = AceGUI:Create("HekiliSettingsPage")
        page:SetCustomData(FERAL)
        local checked = 0
        for _, c in ipairs(page.cards) do
            for _, f in ipairs(c.node.children) do
                if f.key == "kit_fix_fine" then
                    checked = checked + 1
                    assert.is_true(c.reset.disabled, c.node.id)
                end
            end
        end
        assert.are.equal(1, checked)
        AceGUI:Release(page)
        assert.are.same({}, H.errors)
    end)

    it("shows only player text: no harness, gate, re-pin or pack wording", function()
        local tree = P.View(P.Context(FERAL), P.Store(FERAL))
        local texts = {}
        local function walk(n)
            for _, k in ipairs({ "label", "tooltip", "footer", "title", "blurb", "text" }) do
                if type(n[k]) == "string" then
                    texts[#texts + 1] = n[k]
                end
            end
            for _, v in pairs(type(n.list) == "table" and n.list or {}) do
                texts[#texts + 1] = v
            end
            for _, c in ipairs(n.children or {}) do
                walk(c)
            end
        end
        walk(tree)
        assert.is_true(#texts > 20)
        for _, s in ipairs(texts) do
            assert.is_nil(s:find("The wowsims gate runs this", 1, true), s) -- lane A removed the sentence (M4)
            s = s:gsub("%(wowsims%.com%)", "") -- a built-in priority's name, verbatim
            local low = s:lower()
            for _, word in ipairs({ "pack", "gate", "harness", "wowsims", "re%-pin", "used by", "line" }) do
                assert.is_nil(low:find("%f[%a]" .. word), word .. " in: " .. s)
            end
        end
    end)
end)

describe("the settings page host (headless)", function()
    local function core(H, key)
        return H.Hekili.Options.args.packs.plugins.specializations[key].args.core
    end

    it("is one description leaf on each supported spec's tab; the old entries stay in the table, hidden", function()
        local H = feral()
        local f = core(H, "feral")
        assert.are.same({ "description", "HekiliSettingsPage", FERAL }, {
            f.args.settingsPage.type,
            f.args.settingsPage.dialogControl,
            f.args.settingsPage.arg,
        })
        assert.is_false(f.args.settingsPage.hidden())
        assert.is_true(f.args.potion.hidden())
        assert.is_true(f.args.enabled.hidden())
        assert.is_true(f.plugins.settings.behind.hidden())
        assert.is_true(f.args.activeMarker.hidden())
        assert.are.equal(100111, core(H, "balance").args.settingsPage.arg) -- every supported spec (SET-G)
        assert.are.equal(100113, core(H, "guardian").args.settingsPage.arg)
        assert.is_true(core(H, "balance").plugins.settings.barkskin_health.hidden())
        H.Hekili:EmbedSpecOptions() -- a second build wraps nothing twice
        f = core(H, "feral")
        assert.is_true(f.plugins.settings.behind.hidden())
        -- the hidden kill switch: the old page again, no rebuild needed
        H.Hekili.settingsPageOff = true
        assert.is_true(f.args.settingsPage.hidden())
        assert.is_nil(f.args.potion.hidden())
        assert.is_nil(f.plugins.settings.behind.hidden())
        assert.is_false(f.args.activeMarker.hidden()) -- its own rule again: Feral is active
        assert.is_true(f.args.activate.hidden())
    end)

    it("goes on the specs whose class pack declares settingsPage; the core names no spec (S9-6)", function()
        local H = feral()
        assert.is_nil(H.ns.SettingsPage.HOSTS)
        local specs = H.Hekili.Engine.Registry.Kit().specs
        assert.is_true(specs.feral.settingsPage and specs.guardian.settingsPage and specs.balance.settingsPage)
        assert.is_nil(specs.restoration.settingsPage) -- no priorities on Forever: the notice
        specs.balance.settingsPage = nil -- a spec whose pack does not declare it keeps the AceConfig page
        H.Hekili:EmbedSpecOptions()
        assert.is_nil(core(H, "balance").args.settingsPage)
        assert.are.equal("HekiliSettingsPage", core(H, "guardian").args.settingsPage.dialogControl)
    end)

    it("draws the page in the options window, and the old page with the kill switch on", function()
        local H = feral()
        local ACD = H.env.LibStub("AceConfigDialog-3.0")
        H.Hekili:WrapOptionsDialog() -- as the game's open does (the headless load had no dialog yet)
        local function open()
            ACD:SelectGroup("Hekili", "packs", "feral", "core")
            ACD:Open("Hekili")
            local found = {}
            for _, w in ipairs(widgets(ACD.OpenFrames.Hekili)) do
                found[w.type] = (found[w.type] or 0) + 1
            end
            return found
        end
        local found = open()
        assert.are.equal(1, found.HekiliSettingsPage)
        assert.are.equal(11, found.HekiliKitCard) -- three shown, eight advanced-only (SET-D) hidden
        assert.is_nil(found.HekiliPageSlider or found.Slider) -- no field of the old page
        ACD:Close("Hekili")
        H.Hekili.settingsPageOff = true
        found = open()
        assert.is_nil(found.HekiliSettingsPage)
        assert.is_nil(found.HekiliKitCard)
        assert.is_true((found.HekiliPageSlider or 0) >= 5) -- the old page's sliders
        ACD:Close("Hekili")
        assert.are.same({}, H.errors)
    end)

    it("rebuilds the window on a priority pick: the page and the tree's ready check follow", function()
        local H = feral()
        local ACD = H.env.LibStub("AceConfigDialog-3.0")
        local packs, sp = H.Hekili.DB.profile.packs, H.Hekili.DB.profile.specs[FERAL]
        packs["My Feral"] = { spec = FERAL, builtIn = false, lists = { default = {} } }
        H.Hekili:EmbedPackOptions()
        H.Hekili:WrapOptionsDialog()
        ACD:SelectGroup("Hekili", "packs", "feral", "core") -- queues a rebuild of its own (NotifyChange)
        ACD:Open("Hekili")
        local function frame() -- the window's next frame: a queued rebuild runs, then clears itself
            local u = ACD.frame:GetScript("OnUpdate")
            if u then
                u(ACD.frame, 0)
            end
            return u
        end
        frame()
        assert.is_nil(ACD.frame:GetScript("OnUpdate")) -- nothing queued before the pick
        local function find(type)
            for _, w in ipairs(widgets(ACD.OpenFrames.Hekili)) do
                if w.type == type then
                    return w
                end
            end
        end
        -- the priorities whose tree row wears the ready check
        local function marked()
            local out = {}
            local function walk(entries)
                for _, e in ipairs(entries or {}) do
                    if packs[e.value] and e.text:find("ReadyCheck-Ready", 1, true) then
                        out[#out + 1] = e.value
                    end
                    walk(e.children)
                end
            end
            walk(find("TreeGroup").tree)
            table.sort(out)
            return out
        end
        local function pick(name) -- the page's Priority, then the window's next frame (its rebuild)
            field(find("HekiliSettingsPage"), "package"):Fire("OnValueChanged", name)
            assert.is_function(frame()) -- the pick queued the rebuild
            assert.are.equal(name, sp.package)
            local page = find("HekiliSettingsPage")
            assert.are.equal(name, page.ctx.priority) -- rendered again
            assert.are.equal(name, field(page, "package"):GetValue())
            return page.children[1].rows[1].children[2] -- the magnifier
        end
        assert.are.same({ "Feral (wowsims.com)" }, marked())
        assert.is_false(pick("My Feral").disabled)
        assert.are.equal(FERAL, H.Hekili.Engine.Output.status.specID) -- Feral stays active: no spec change rebuilt it
        assert.are.same({ "My Feral" }, marked())
        assert.is_true(pick("(none)").disabled) -- nothing to open
        assert.are.same({}, marked())
        assert.is_false(pick("Feral (wowsims.com)").disabled)
        assert.are.same({ "Feral (wowsims.com)" }, marked())
        ACD:Close("Hekili")
        assert.are.same({}, H.errors)
    end)
end)
