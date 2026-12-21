-- tests/Forever/wowui_harness_h1_spec.lua (editor plan H1, the shared UI harness wave 1): the harness pieces on
-- Hekili's real UI: a kit control in the sealed env, the options window laid out by the deferred OnSizeChanged settle
-- with XML template parts, ScrollFrame clipping, keys and focus on AceGUI's EditBox, tooltip and hyperlink capture,
-- and a real save / reload of the SavedVariables into a fresh instance.
local headless = require("Game.harness.headless")
local dlw = require("Forever.helpers.druid_loop_world")
local input = require("vendor.wowui-harness.input")
local saved = require("vendor.wowui-harness.saved")

local FERAL = 100112

local function feral(sv)
    sv = sv or {}
    local H = headless.new({
        character = dlw.Feral.character(),
        pack = "Feral (wowsims.com)",
        saved = sv.HekiliDB,
        cdmProof = sv.HekiliCDMProof,
        cdmLayout = sv.HekiliCDMLayout,
    })
    assert.are.same({}, H.loadErrors)
    H.Hekili:EmbedSpecOptions()
    H.Hekili:EmbedPackOptions()
    return H
end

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
            return f.widget
        end
    end
end

-- the harness with every H1 area this file uses
local function harness(H)
    H.FontMetrics(7, 14)
    return H.WowUI().use("scripts").use("keys").use("tooltip").use("templates").use("sealed")
end

local function settingsPage(H)
    local page = H.env.LibStub("AceGUI-3.0"):Create("HekiliSettingsPage")
    page.frame:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 0, 0)
    page.frame:Show()
    page:SetCustomData(FERAL)
    page:SetWidth(700)
    return page
end

-- the TOC's SavedVariables names (all of them go in a sealed run's `saved`, and through a save / reload)
local function tocSaved()
    local names = {}
    for line in io.lines("src/Hekili/Hekili.toc") do
        local list = line:match("^## SavedVariables%a*: (.+)$")
        for name in (list or ""):gmatch("[%w_]+") do
            names[#names + 1] = name
        end
    end
    return names
end

local function behindSetting(H)
    local sp = H.Hekili.DB.profile.specs[FERAL]
    return sp.packSettings[H.ns.PackID(sp.package)].behind
end

describe("the wowui harness H1 pieces on Hekili's UI", function()
    it("sealed env: a kit toggle opened, hovered, clicked and released writes nothing outside its frames", function()
        local H = feral()
        local W = harness(H)
        local K, AceGUI = H.ns.UIKit, H.env.LibStub("AceGUI-3.0")
        local tip = H.env.GameTooltip
        local toggle = AceGUI:Create("HekiliKitToggle") -- made before the run: AceGUI may hand out a pooled frame
        toggle.frame:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 0, 0)
        local changed = {}
        -- the K0 recipe: the addon out of reach, the namespace watched one level deep, every TOC saved variable. The
        -- kit resolves every text through the addon global (Kit/Tokens.lua K.Resolve), so the global cannot be hidden:
        -- a stand-in with that one method takes its place, and the real table is watched (files keep a reference to it).
        H.env.Hekili = {
            ResolveTokens = function(_, ...)
                return H.Hekili:ResolveTokens(...)
            end,
        }
        local opts = {
            own = { toggle.frame },
            allow = { tip },
            saved = tocSaved(),
            hide = { { H.ns, "Apl" }, { H.ns, "L" } },
            watch = { ns = H.ns, addon = H.Hekili },
            depth = { ns = 1, addon = 1 },
        }
        W.sealed(opts, function()
            toggle:SetCallback("OnValueChanged", function(_, _, v)
                changed[#changed + 1] = v -- the caller owns the result
            end)
            toggle:SetLabel("Always Behind")
            toggle:SetTooltip("Hold the bleed.", "Default: off")
            toggle:SetImage("Interface\\Icons\\Ability_Druid_Rake")
            toggle:SetWidth(300)
            toggle.frame:Show()
            input.Fire(toggle.frame, "OnEnter")
            assert.are.equal(toggle.frame, W.tooltip().owner)
            assert.are.same({ "Always Behind", "Hold the bleed.", "Default: off" }, W.tooltip().lines)
            input.Click(toggle.cb.frame)
            input.Fire(toggle.frame, "OnLeave")
        end)
        assert.are.same({ true }, changed)
        -- the kit's own size tokens, read, not retyped: the icon before the label is the stock box size
        local img = W.rect(toggle.imageTex)
        assert.are.same({ K.Metrics.BOX, K.Metrics.BOX }, { img.width, img.height })
        W.sealed(opts, function() -- released while open: AceGUI's release path, still nothing written outside
            AceGUI:Release(toggle)
        end)
        toggle = AceGUI:Create("HekiliKitToggle")
        opts.own = { toggle.frame }
        -- red: the same run with a caller that writes the profile itself is refused, naming the write
        local ok, err = pcall(W.sealed, opts, function()
            toggle:SetCallback("OnValueChanged", function(_, _, v)
                H.env.HekiliDB.profileKeys.planted = v
            end)
            input.Click(toggle.cb.frame)
        end)
        assert.is_false(ok)
        assert.is_truthy(tostring(err):find("HekiliDB.profileKeys.planted (nil -> true)", 1, true), err)
        H.env.HekiliDB.profileKeys.planted = nil
        -- a new global from the callback: AceGUI's safecall swallows the refusal into the error handler, the run fails
        local e0 = #H.errors
        ok, err = pcall(W.sealed, opts, function()
            toggle:SetCallback("OnValueChanged", function()
                H.env.PlantedByCallback = true
            end)
            input.Click(toggle.cb.frame)
        end)
        assert.is_false(ok)
        assert.is_truthy(tostring(err):find("global PlantedByCallback (refused at the write)", 1, true), err)
        assert.are.equal(e0 + 1, #H.errors) -- the swallowed raise, in the client's error handler
        H.errors[#H.errors] = nil
        -- a raw setter on another control's leaf, and a field on the namespace
        local other = AceGUI:Create("HekiliKitToggle")
        ok, err = pcall(W.sealed, opts, function()
            other.cb.frame:SetChecked(true)
        end)
        assert.is_false(ok)
        assert.is_truthy(tostring(err):find("SetChecked (refused at the call)", 1, true), err)
        ok, err = pcall(W.sealed, opts, function()
            H.ns.planted = true
        end)
        assert.is_false(ok)
        assert.is_truthy(tostring(err):find("ns.planted (nil -> true)", 1, true), err)
        H.ns.planted = nil
        H.env.Hekili = H.Hekili
        assert.are.same({}, H.errors)
    end)
    -- the Feral page in the real options window (AceConfigDialog: Frame, TreeGroup, TabGroup, ScrollFrame)
    local function optionsWindow(templates)
        local H = feral()
        H.FontMetrics(7, 14)
        local W = H.WowUI().use("scripts")
        if templates then
            W.use("templates")
        end
        local ACD = H.env.LibStub("AceConfigDialog-3.0")
        H.Hekili:WrapOptionsDialog()
        ACD:SelectGroup("Hekili", "packs", "feral", "core")
        ACD:Open("Hekili")
        local page, scroll
        for _, w in ipairs(widgets(ACD.OpenFrames.Hekili)) do
            if w.type == "HekiliSettingsPage" then
                page = w
            elseif w.type == "ScrollFrame" then
                scroll = w
            end
        end
        assert.are.same({}, H.errors)
        return H, W, page, scroll
    end

    it("options window: the deferred settle lays the page out at its scroll child's width (POC: 58)", function()
        local _, W0 = optionsWindow(false)
        local ok, err = pcall(W0.settle) -- no pcall in the settle: the tree's buttons need their template parts
        assert.is_false(ok)
        assert.is_truthy(tostring(err):find("AceGUIContainer-TreeGroup", 1, true), err)
        local H, W, page, scroll = optionsWindow(true)
        local content = page.frame:GetParent()
        assert.are.equal(scroll.content, content)
        local width = W.rect(content).width
        assert.are_not.equal(width, page.frame.width) -- before the settle: the width AceGUI read too early
        assert.is_true(W.settle() > 0)
        assert.are.equal(width, page.frame.width)
        assert.are.equal(width, W.rect(page.frame).width)
        -- the page's height (the kit's measure) holds its rows as the solver places them: the last row ends at its foot
        local last = page.children[#page.children]
        assert.are.equal(W.rect(page.frame).bottom, W.rect(last.frame).bottom)
        assert.are.same({}, H.errors)
    end)

    it("options window resize: page width == scroll child at every size, AceGUI's bar fix included", function()
        local H, W, page, scroll = optionsWindow(true)
        local win = page.frame
        while win:GetParent() ~= H.env.UIParent do
            win = win:GetParent()
        end
        W.settle()
        local content = page.frame:GetParent()
        local w0, h0 = W.rect(win).width, W.rect(win).height
        local start = W.rect(page.frame).width
        local seen = {}
        local sizes = { 900, 800, { 700, 500 }, 600, { nil, 200 }, { nil, 1000 }, 560, 1200, { 700, 500 } }
        for _, w in ipairs(W.steps(700, 690, 1)) do
            sizes[#sizes + 1] = w
        end
        for _, w in ipairs(W.steps(690, 700, 1)) do
            sizes[#sizes + 1] = w
        end
        W.resizeSweep(win, sizes, function(_, i)
            local cw = W.rect(content).width
            assert.are.equal(cw, page.frame.width, "step " .. i) -- AceGUI's own field
            assert.are.equal(cw, W.rect(page.frame).width, "step " .. i)
            -- the bar shows exactly when the page overflows the view (AceGUI's FixScroll, deferred to OnUpdate)
            local over = W.rect(page.frame).height > W.rect(scroll.scrollframe).height + 2
            assert.are.equal(over, scroll.scrollbar:IsShown(), "step " .. i)
            seen[i] = cw
        end)
        assert.are.equal(349, seen[6]) -- 600 x 1000, height only: the page fits, the bar goes, the view widens
        assert.are.equal(329, seen[5]) -- 600 x 200: the bar is back
        assert.are.same({ w0, h0 }, { W.rect(win).width, W.rect(win).height })
        assert.are.equal(start, W.rect(page.frame).width) -- start equals end
        assert.are.same({}, H.errors)
    end)

    it("options window clipping: a toggle below the scroll frame's fold is not drawn and takes no click", function()
        local H, W, page, scroll = optionsWindow(true)
        W.settle()
        local view = W.rect(scroll.scrollframe)
        local below
        for _, f in ipairs(page.fields) do
            local w = f.widget
            if not below and w.cb and w.frame:IsVisible() and W.rect(w.frame).top >= view.bottom then
                below = w
            end
        end
        assert.is_table(below)
        local r = W.rect(below.cb.frame)
        local x, y = r.left + r.width / 2, r.top + r.height / 2
        assert.is_nil(W.visibleRect(below.cb.frame))
        assert.are_not.equal(below.cb.frame, input.ClickAt(H.frames, W.solved, x, y))
        local before = below:GetValue()
        scroll:SetScroll(1000) -- AceGUI's scroll: the content moves up by its anchors
        r = W.rect(below.cb.frame)
        assert.is_table(W.visibleRect(below.cb.frame))
        assert.are.equal(below.cb.frame, input.ClickAt(H.frames, W.solved, r.left + r.width / 2, r.top + r.height / 2))
        assert.are_not.equal(before, below:GetValue())
        assert.are.same({}, H.errors)
    end)

    it("anchored text: AceGUI's CheckBox label and description measure at the width their anchors give", function()
        local H = feral()
        local W = harness(H)
        local cb = H.env.LibStub("AceGUI-3.0"):Create("CheckBox")
        cb.frame:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 0, 0)
        cb.frame:Show()
        cb:SetWidth(160)
        cb:SetLabel("Use Defensive Items Below Health")
        cb:SetDescription("Use a defensive trinket or potion when your health falls below the threshold.")
        local label, desc = W.rect(cb.text), W.rect(cb.desc)
        assert.is_true(W.solved(cb.text).wFromPoints) -- its width comes from its LEFT and RIGHT anchors
        assert.is_true(label.width < cb.text:GetUnboundedStringWidth())
        assert.are.equal(label.width, cb.text:GetStringWidth())
        assert.are.equal(W.text(cb.text).lines, cb.text:GetNumLines())
        assert.is_true(cb.text:GetNumLines() > 1)
        -- the description's SetWidth (width - 30) loses to its two anchors, as in the client
        assert.is_true(desc.width < rawget(cb.desc, "__w"))
        assert.are.equal(W.text(cb.desc).height, cb.desc:GetStringHeight())
        assert.are.equal(W.rect(cb.frame).height - cb.desc:GetStringHeight(), 28) -- AceGUI: 28 + the text's height
        assert.are.same({}, H.errors)
    end)

    it("keys: AceGUI's EditBox takes typing, Enter and Escape while focused; no other frame sees them", function()
        local H = feral()
        local W = harness(H)
        local AceGUI = H.env.LibStub("AceGUI-3.0")
        local eb = AceGUI:Create("EditBox")
        eb.frame:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 0, 0)
        eb:SetWidth(200)
        eb.frame:Show()
        local entered = {}
        eb:SetCallback("OnEnterPressed", function(_, _, text)
            entered[#entered + 1] = text
        end)
        local other = H.CreateFrame("Frame", nil, H.env.UIParent) -- a keyboard frame that propagates nothing
        other:EnableKeyboard(true)
        local seen = {}
        other:SetScript("OnKeyDown", function(_, key)
            seen[#seen + 1] = key
        end)
        eb:SetFocus()
        assert.are.equal(eb.editbox, W.focus())
        W.type("42")
        assert.is_false(W.key("ENTER").game)
        assert.are.same({ "42" }, entered)
        W.key("ESCAPE") -- AceGUI's OnEscapePressed clears the focus
        assert.is_nil(W.focus())
        assert.are.same({}, seen)
        assert.is_false(W.key("ESCAPE").game) -- no focus now: the keyboard frame keeps it (propagation off)
        assert.are.same({ "ESCAPE" }, seen)
        assert.are.same({}, H.errors)
    end)

    it("hyperlink capture: a |H link's Enter and Click reach the frame with the link and its rect", function()
        local H = feral()
        local W = harness(H)
        local box = H.CreateFrame("Frame", nil, H.env.UIParent)
        box:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 0, 0)
        box:SetSize(420, 70)
        box:SetHyperlinksEnabled(true)
        local fs = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetPoint("TOPLEFT", 8, -8)
        fs:SetWidth(404)
        fs:SetText("when |Hhekapl:buff:frenzy|h[frenzy]|h is up")
        local tip = H.env.GameTooltip
        box:SetScript("OnHyperlinkEnter", function(self, link, _, region, x, y, w, h)
            tip:SetOwner(self, "ANCHOR_CURSOR")
            tip:SetText(("%s @%s,%s %sx%s %s"):format(link, x, y, w, h, tostring(region == fs)))
            tip:Show()
        end)
        local clicked
        box:SetScript("OnHyperlinkClick", function(_, link, _, button)
            clicked = link .. " " .. button
        end)
        W.hyperlink("Enter", fs, 1)
        W.hyperlink("Click", fs, 1)
        assert.are.same({ "hekapl:buff:frenzy @35,0 56x14 true" }, W.tooltip().lines) -- "when " is 5 x 7 px
        assert.are.equal("hekapl:buff:frenzy LeftButton", clicked)
    end)

    it("save / reload: a setting clicked on the page survives the SavedVariables text into a fresh instance", function()
        -- every saved variable non-nil, so the reload carries each (a CDM proof store and a managed-layout table)
        local H = feral({
            HekiliCDMProof = { v = 1, items = { [501] = { key = "rake", viewer = 4, unit = 1, silent = 0 } } },
            HekiliCDMLayout = {},
        })
        local W = harness(H)
        local page = settingsPage(H)
        local behind = field(page, "behind")
        local r = W.rect(behind.frame)
        input.ClickAt(H.frames, W.solved, r.left + 20, r.top + r.height / 2)
        assert.is_true(behindSetting(H))
        local names = tocSaved()
        assert.are.same({ "HekiliDB", "HekiliCDMProof", "HekiliCDMLayout" }, names)
        H.Fire("PLAYER_LOGOUT") -- the client's logout first: AceDB strips its defaults here
        local text = saved.Write(H.env, names)
        local back = saved.Read(text)
        assert.are_not.equal(H.env.HekiliDB, back.HekiliDB)
        local H2 = feral(back) -- all three, as the client hands them to the addon
        for _, name in ipairs(names) do
            assert.is_table(back[name], name)
            assert.are.equal(back[name], H2.env[name], name)
        end
        assert.is_true(behindSetting(H2))
        local page2 = settingsPage(H2)
        assert.is_true(field(page2, "behind"):GetValue())
        assert.are.same({}, H.errors)
        assert.are.same({}, H2.errors)
    end)
end)
