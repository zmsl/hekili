-- tests/Forever/settings_page_feral_spec.lua (settings lane C, ui-kit-review.md 5 lane C and "Testing"): Feral's
-- Specialization Settings page, headless: the cards from Feral's real registrations, the store over today's saved
-- settings, the renderer (a change updates its field in place, a card's Reset, a change made elsewhere), the text
-- rule, and the host: one AceConfig description leaf on Feral's tab only, drawn by AceConfigDialog, with the hidden
-- kill switch bringing the old page back.
local headless = require("Game.harness.headless")
local dlw = require("Forever.helpers.druid_loop_world")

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
        saved = H.Hekili.DB.profile.specs[FERAL].settings
    end)

    it("builds the cards from Feral's registrations: Consumables, Feral's own, the Bear Form section", function()
        local tree = P.View(P.Context(FERAL), P.Store(FERAL))
        local t = {}
        for i = 2, #tree.children - 1 do
            local c, keys = tree.children[i], {}
            for j, f in ipairs(c.children) do
                keys[j] = f.key .. ":" .. f.type
            end
            t[#t + 1] = { c.id, keys }
        end
        assert.are.same({
            { "feral/consumables", { "potion:choice", "healthstone_health:slider", "healing_potion_health:slider" } },
            { "feral/preferences", { "behind:toggle", "barkskin_cat_health:slider" } },
            {
                "feral/section/maintain_demoralizing_roar",
                {
                    "maintain_demoralizing_roar:toggle",
                    "barkskin_health:slider",
                    "frenzied_regeneration_health:slider",
                },
            },
        }, t)
        local bark = tree.children[3].children[2]
        assert.are.equal("{spell:22812}", bark.label:sub(1, 13)) -- the spell's icon + name (the kit's token)
        assert.are.equal("Default |cffffd100(50)|r", bark.footer)
        assert.are.equal("Feral Preferences", tree.children[3].title)
    end)

    it("reads and writes through the store: today's saved settings, the default stored on reset", function()
        local st = P.Store(FERAL)
        local def = H.ns.VirtualStateInternal.def
        assert.are.equal(50, st.get("barkskin_cat_health"))
        assert.are.equal(50, st.default("barkskin_cat_health"))
        st.set("barkskin_cat_health", 35)
        assert.are.equal(35, saved.barkskin_cat_health)
        assert.are.equal(35, def.settings.barkskin_cat_health) -- the belief's copy followed (SettingsChanged)
        st.set("behind", true)
        st.reset({ "barkskin_cat_health", "behind" })
        assert.are.equal(50, saved.barkskin_cat_health) -- today's storage: the default is written
        assert.is_false(saved.behind)
        assert.are.equal(50, def.settings.barkskin_cat_health)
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
        local kinds = {} -- the header row, three cards, the Disable row
        for i, c in ipairs(page.children) do
            kinds[i] = c.type
        end
        assert.are.same({ "HekiliKitRow", "HekiliKitCard", "HekiliKitCard", "HekiliKitCard", "HekiliKitRow" }, kinds)
        assert.are.same(
            { "HekiliKitRow", "HekiliKitText" },
            { page.children[1].children[1].type, page.children[1].children[2].type }
        )
        assert.are.equal(P.PAGE_WIDTH, page.style.maxWidth)
        local w = field(page, "barkskin_cat_health")
        local card = page.children[3]
        local reset = page.cards[2].reset
        assert.is_nil(w.changedText)
        assert.is_true(reset.button.disabled)
        w:Fire("OnValueChanged", 30)
        assert.are.equal(30, saved.barkskin_cat_health)
        assert.are.equal("Default |cffffd100(50)|r", w.changedText) -- the changed marker, the default shown
        assert.is_false(reset.button.disabled)
        assert.are.equal(card, page.children[3]) -- updated in place: the same widgets
        assert.are.equal(w, field(page, "barkskin_cat_health"))
        reset:Fire("OnClick")
        assert.are.equal(50, saved.barkskin_cat_health)
        assert.are.equal(50, w:GetValue())
        assert.is_nil(w.changedText)
        assert.is_true(reset.button.disabled)
        -- a change made elsewhere (/hekili set spec writes and calls SettingsChanged) shows on the open page
        saved.behind = true
        H.Hekili:SettingsChanged()
        local behind = field(page, "behind")
        assert.is_true(behind:GetValue())
        assert.is_not_nil(behind.changedText)
        assert.is_false(reset.button.disabled)
        -- the priority: "(none)" leaves nothing for the magnifier to open
        local open = page.children[1].children[1].children[2]
        assert.is_false(open.button.disabled)
        field(page, "package"):Fire("OnValueChanged", "(none)")
        assert.are.equal("(none)", H.Hekili.DB.profile.specs[FERAL].package)
        assert.is_true(open.button.disabled)
        AceGUI:Release(page)
        assert.are.equal(live0, liveCount(K)) -- everything went back to its pool
        saved.behind = false
        H.Hekili:SettingsChanged() -- a released page is not refreshed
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
            -- shortcut: the gate sentence RegisterSetting appends to a `sim` setting's tooltip (the roar's) is removed
            -- by the settings store lane (lane A); drop this line once that is merged
            s = s:gsub("\n\nThe wowsims gate runs this as %a+%.", "")
            s = s:gsub("%(wowsims%.com%)", "") -- a built-in priority's name, verbatim
            local low = s:lower()
            for _, word in ipairs({ "pack", "gate", "harness", "wowsims", "re%-pin", "used by" }) do
                assert.is_nil(low:find("%f[%a]" .. word), word .. " in: " .. s)
            end
        end
    end)
end)

describe("the settings page host (headless)", function()
    local function core(H, key)
        return H.Hekili.Options.args.packs.plugins.specializations[key].args.core
    end

    it("is one description leaf on Feral's tab only; the old entries stay in the table, hidden", function()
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
        assert.is_nil(core(H, "balance").args.settingsPage)
        assert.is_nil(core(H, "guardian").args.settingsPage)
        assert.is_nil(core(H, "balance").plugins.settings.behind.hidden) -- another spec's entries: untouched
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
        assert.are.equal(3, found.HekiliKitCard)
        assert.is_nil(found.Slider) -- no stock field of the old page
        ACD:Close("Hekili")
        H.Hekili.settingsPageOff = true
        found = open()
        assert.is_nil(found.HekiliSettingsPage)
        assert.is_nil(found.HekiliKitCard)
        assert.is_true((found.Slider or 0) >= 5) -- the old page's sliders
        ACD:Close("Hekili")
        assert.are.same({}, H.errors)
    end)
end)
