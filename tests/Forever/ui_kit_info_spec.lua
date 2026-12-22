-- tests/Forever/ui_kit_info_spec.lua (APL editor design 2.5, 3.7, V26, lane K2): the info entry's lines, the text whose
-- names answer the pointer, and the info window with its own way back.
local contract = require("Forever.helpers.kit_contract")

local UP = {
    title = "Up",
    kind = "Property",
    summary = "True while it is on you.",
    details = "More words.",
    example = "buff.x.up|time<3",
    type = "Yes/No",
    value = "Yes",
    see = { "obj:x", "gone", "nameless" },
}
local OBJ = { title = "{spell:6603}", kind = "Buffs", spell = 6603, see = { "field:x.up" } }
local TOPICS = { ["field:x.up"] = UP, ["obj:x"] = OBJ, nameless = { summary = "No title." } }

describe("the UI kit info", function()
    local C, W, K, host, log, asked
    before_each(function()
        C = contract.new()
        W, K, log = C.W, C.K, {}
        host = C.host(800, 600)
        asked = nil
        rawset(C.env.GameTooltip, "SetSpellByID", function(t, id) -- the client knows the spell: its tooltip comes up
            asked = id
            t:Show()
        end)
    end)
    after_each(function()
        assert.are.same({}, C.H.errors)
    end)

    local function lines()
        local out = {}
        for _, l in ipairs(W.tooltip().lines) do
            out[#out + 1] = type(l) == "table" and (l.text or l[1]) or l
        end
        return out
    end

    it("shows an entry in the kit's one tooltip, its lines under its title", function()
        K.Info.Tooltip(host, UP, "Not now.")
        assert.are.equal(host, W.tooltip().owner)
        assert.are.same({ "Up", K.InfoTip(UP).text, "Not now." }, lines())
        K.HideTip(host)
        assert.is_falsy(W.tooltip().shown)
    end)

    it("a title is plain, but for its tokens, wherever it stands", function()
        for _, e in ipairs({ { title = "a|b {spell:6603}", summary = "S" }, { title = "a|b {spell:6603}" } }) do
            K.Info.Tooltip(host, e)
            assert.are.equal("a||b <spell 6603>", lines()[1])
            assert.is_truthy(K.InfoHint(e):find("a||b {spell:6603}", 1, true))
        end
        K.HideTip(host)
    end)

    it("makes one entry's lines for every place that shows it", function()
        local function said(list)
            local out = {}
            for i, l in ipairs(list) do
                out[i] = l.role .. ": " .. l.text
            end
            return out
        end
        assert.are.same({
            "kind: Property",
            "summary: True while it is on you.",
            "details: More words.",
            "example: buff.x.up||time<3", -- plain text: its | is drawn
            "type: Yes/No",
            "value: Yes",
        }, said(K.InfoLines(UP)))
        assert.are.same(
            { "kind: Property", "summary: True while it is on you.", "type: Yes/No", "value: Yes" },
            said(K.InfoLines(UP, true))
        )
        assert.are.same({ "value: 3 s" }, said(K.InfoLines({ value = 3, unit = "s" })))
        assert.are.same({}, K.InfoLines({ title = "X" }))
        assert.are.equal(
            "|cffffd100Up|r  |cffa19d92Property|r  |cffe6e2d6True while it is on you.|r  |cffa19d92Yes/No|r  |cff6fdc6fYes|r",
            K.InfoHint(UP)
        )
        local tip = K.InfoTip(OBJ)
        assert.are.same({ 6603, "{spell:6603}", "|cffa19d92Buffs|r" }, { tip.spell, tip.title, tip.text })
        local whole = { title = "A", summary = "B", item = 5, issue = "C", warning = true, footer = "D" }
        assert.are.same(
            { title = "A", text = "|cffe6e2d6B|r", item = 5, issue = "C", warning = true, footer = "D" },
            K.InfoTip(whole)
        )
        assert.are.equal("Plain", K.InfoTip("Plain"))
        assert.are.equal("Help", K.InfoTip({ title = "A", text = "Help" }).text) -- a plain tooltip entry stays what it is
    end)

    describe("text with spans", function()
        local TEXT = "{spell:6603} is up & a|b"
        local SPANS = {
            { from = 1, to = 12, kind = "name", key = "obj:x" },
            { from = 17, to = 18, kind = "name", key = "field:x.up" },
            { from = 22, to = 24, kind = "code" },
        }
        local function make(o)
            local w = C.AceGUI:Create("HekiliKitText")
            w.frame:SetParent(host)
            w.frame:SetPoint("TOPLEFT", host, "TOPLEFT", 10, -10)
            w.frame:Show()
            w:SetWidth(600)
            w:SetOptions(o or {
                text = TEXT,
                spans = SPANS,
                colors = { name = "link", code = "gold" },
                tip = function(key)
                    return TOPICS[key]
                end,
                onOpen = function(key)
                    log[#log + 1] = key
                end,
            })
            return w
        end

        it("draws the zones round the names as they resolve, and a plain | as itself", function()
            local w = make()
            assert.are.equal(
                "|cff71d5ff|Hkitspan:1|h<spell 6603>|h|r is |cff71d5ff|Hkitspan:2|hup|h|r & |cffffd100a||b|r",
                w.fs:GetText()
            )
            w:SetOptions({ text = "a|b" })
            assert.are.equal("a||b", w.fs:GetText())
        end)

        it("shows a zone's tooltip at the zone, and only its own hides it", function()
            local w = make()
            local at = W.hyperlink("Enter", w.fs, 2)
            local t = W.tooltip()
            assert.is_true(t.shown)
            assert.are.same(
                { w.fs:GetLeft() + at.x, w.fs:GetBottom() + at.y, at.width, at.height },
                { t.owner:GetLeft(), t.owner:GetBottom(), t.owner:GetWidth(), t.owner:GetHeight() }
            )
            assert.is_true(at.x > 0)
            assert.are_not.equal(w.frame, t.owner)
            assert.is_falsy(t.owner:IsMouseEnabled()) -- it lies over the link: the pointer must reach that
            assert.are.equal("Up", lines()[1])
            W.hyperlink("Leave", w.fs, 2)
            assert.is_falsy(W.tooltip().shown)
            W.hyperlink("Enter", w.fs, 1)
            assert.are.equal(6603, asked)
            w:SetOptions({ text = "new" }) -- the words under the pointer went
            assert.is_falsy(W.tooltip().shown)
        end)

        it("hands a left click's key to its caller, and closes the tooltip", function()
            local w = make()
            W.hyperlink("Enter", w.fs, 2)
            W.hyperlink("Click", w.fs, 2, "RightButton")
            assert.are.same({}, log)
            W.hyperlink("Click", w.fs, 2)
            assert.are.same({ "field:x.up" }, log)
            assert.is_falsy(W.tooltip().shown)
        end)

        it("has no zones when nobody answers them", function()
            local w = make({ text = "up", spans = { { from = 1, to = 2, kind = "name", key = "k" } }, colors = {} })
            assert.are.equal("up", w.fs:GetText())
        end)

        it("a number is a text", function()
            local w = C.AceGUI:Create("HekiliKitText")
            w:SetOptions({ text = 5 })
            assert.are.equal("5", w.fs:GetText())
        end)

        it("SetOptions takes a plain text, SetText markup; a name that comes late changes neither", function()
            local name = "?"
            local r = contract.resolver(C.H.Hekili)
            K.UseResolver(r)
            r:RegisterToken("late", function()
                return name
            end, function() end)
            local w = make({ text = "a|b {late:1}" })
            local m = make({ text = "x" })
            m:SetText("|cffff0000a||b|r {late:1}")
            local zoned =
                make({ text = "a|{late:1}", spans = { { from = 3, to = 10, kind = "name", key = "k" } }, tip = print })
            name = "Arrived"
            for _, t in ipairs({ w, m, zoned }) do
                t:OnTokenData()
            end
            assert.are.same(
                { "a||b Arrived", "|cffff0000a||b|r Arrived", "a|||Hkitspan:1|hArrived|h" },
                { w.fs:GetText(), m.fs:GetText(), zoned.fs:GetText() }
            )
            zoned:SetText("a|r") -- markup has no spans: their places were the other text's
            assert.are.equal("a|r", zoned.fs:GetText())
            assert.is_nil(zoned.spans)
        end)

        it("takes the mouse for its links alone: without one it is a text like any other", function()
            local function hears(w)
                return { w.frame:IsMouseEnabled() or false, w.frame:GetHyperlinksEnabled() }
            end
            local w = C.AceGUI:Create("HekiliKitText")
            w:SetText("up")
            assert.is_nil(w.frame:GetScript("OnHyperlinkEnter"))
            assert.is_nil(w.frame:GetScript("OnMouseDown"))
            assert.are.same({ false, false }, hears(w))
            w = make()
            assert.are.same({ true, true }, hears(w))
            w:SetOptions({ text = "up", spans = { { from = 1, to = 2, kind = "name" } }, tip = print })
            assert.are.same({ false, false }, hears(w))
            w = make()
            C.AceGUI:Release(w)
            assert.are.same({ false, false }, hears(w))
        end)

        it("comes back clean from the pool, its tooltip closed", function()
            local fresh, again = C.recycles("HekiliKitText", function(w)
                w.frame:SetParent(host)
                w.frame:SetPoint("TOPLEFT")
                w.frame:Show()
                w:SetWidth(600)
                w:SetOptions({
                    text = TEXT,
                    spans = SPANS,
                    tip = function()
                        return UP
                    end,
                })
                W.hyperlink("Enter", w.fs, 2)
            end)
            assert.are.same(fresh, again)
            assert.is_falsy(W.tooltip().shown)
        end)
    end)

    describe("window", function()
        local function open(key, more)
            local o = {
                key = key or "field:x.up",
                parent = host,
                words = { back = "Back", see = "See also" },
                info = function(k)
                    return TOPICS[k]
                end,
                onCancel = function(how)
                    log[#log + 1] = how
                end,
            }
            for k, v in pairs(more or {}) do
                o[k] = v
            end
            return K.Info.Open(o)
        end
        -- the texts on show, top to bottom, without their codes
        local function shown(dlg)
            local out = {}
            local function walk(w)
                if w.fs and w.type ~= "HekiliKitIcon" then
                    out[#out + 1] =
                        w.fs:GetText():gsub("|cff%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")
                end
                for _, c in ipairs(w.children or {}) do
                    walk(c)
                end
            end
            walk(dlg.body)
            return out
        end
        local function find(w, typeName)
            for _, c in ipairs(w.children or {}) do
                local hit = c.type == typeName and c or find(c, typeName)
                if hit then
                    return hit
                end
            end
        end
        local function last(dlg)
            local page = find(dlg.body, "HekiliKitCard") or dlg.body
            return page.children[#page.children]
        end
        local FIRST = {
            "Up",
            "Property",
            "True while it is on you.",
            "More words.",
            "buff.x.up||time<3",
            "Yes/No",
            "Yes",
            "See also",
            "<spell 6603>", -- "gone" has no entry, "nameless" no title: no dead link
        }

        it("follows a link, and goes back to where it was", function()
            local dlg = open()
            assert.are.same(FIRST, shown(dlg))
            assert.is_nil(find(dlg.body, "HekiliKitIcon")) -- nowhere to go back to
            local h = dlg.frame:GetHeight()
            W.hyperlink("Click", last(dlg).fs, 1)
            assert.are.same({ "<spell 6603>", "Buffs", "See also", "Up" }, shown(dlg))
            assert.is_true(dlg.frame:GetHeight() < h) -- as high as what it shows
            W.hyperlink("Click", last(dlg).fs, 1)
            assert.are.same(FIRST, shown(dlg))
            find(dlg.body, "HekiliKitIcon"):Fire("OnClick")
            assert.are.equal("<spell 6603>", shown(dlg)[1])
            find(dlg.body, "HekiliKitIcon"):Fire("OnClick")
            assert.are.same(FIRST, shown(dlg))
            assert.is_nil(find(dlg.body, "HekiliKitIcon"))
            assert.are.equal("open", dlg.status)
            assert.are.same({}, log)
        end)

        it("shows the game's own tooltip on the name of a spell", function()
            local dlg = open("obj:x")
            W.hyperlink("Enter", find(dlg.body, "HekiliKitText").fs, 1)
            assert.are.equal(6603, asked)
        end)

        it("wraps a long title beside the way back", function()
            local long = ("word "):rep(40)
            TOPICS.long = { title = long, see = { "long" } }
            local dlg = open("long", { width = 300 })
            assert.are.equal(300, dlg.frame:GetWidth())
            local f, fs = last(dlg).frame, last(dlg).fs -- the harness models no link that wraps
            f:GetScript("OnHyperlinkClick")(f, "kitspan:1", "", "LeftButton", fs)
            TOPICS.long = nil
            local t = find(dlg.body, "HekiliKitText")
            assert.is_true(t.frame:GetRight() <= dlg.body.frame:GetRight())
            assert.is_true(t.frame:GetHeight() > 28)
            assert.is_true(t.frame:GetLeft() >= find(dlg.body, "HekiliKitIcon").frame:GetRight())
        end)

        it("a topic longer than the window's greatest height scrolls, and the next one starts at its top", function()
            TOPICS.long = { title = "Long", details = ("word "):rep(3000), see = { "long" } }
            local dlg = open("long")
            assert.is_true(dlg.frame:GetHeight() < host:GetHeight())
            local card = find(dlg.body, "HekiliKitCard")
            local function scrolled() -- from its top, by the wheel
                assert.are.equal(0, card.view:GetVerticalScroll())
                card.view:GetScript("OnMouseWheel")(card.view, -1)
                assert.is_true(card.view:GetVerticalScroll() > 0)
            end
            scrolled()
            W.hyperlink("Click", last(dlg).fs, 1)
            scrolled()
            find(dlg.body, "HekiliKitIcon"):Fire("OnClick")
            scrolled()
            TOPICS.long = nil
        end)

        it("stays on its page when the caller's info raises for the next one", function()
            TOPICS.bad = { title = "Bad", see = { "raises" } }
            TOPICS.start = { title = "Start", see = { "bad" } }
            local dlg = open("start", {
                info = function(k)
                    return k == "raises" and error("no such topic") or TOPICS[k]
                end,
            })
            TOPICS.bad, TOPICS.start = nil, nil
            local before = shown(dlg)
            assert.is_false(pcall(W.hyperlink, "Click", last(dlg).fs, 1))
            assert.are.same(before, shown(dlg))
            assert.is_nil(find(dlg.body, "HekiliKitIcon")) -- no way back to where it still is
            local h = dlg.frame:GetHeight()
            last(dlg):SetOptions({ text = ("word "):rep(200) })
            assert.is_true(dlg.frame:GetHeight() > h) -- and it is laid out as before
            dlg:Close("done")
            assert.are.same({ "done" }, log)
        end)

        it("only ever ends in onCancel, once", function()
            local dlg = open()
            dlg:Close("done")
            dlg:Close("again")
            assert.are.same({ "done" }, log)
            open()
            W.key("ESCAPE")
            assert.are.same({ "done", "escape" }, log)
            assert.is_nil(open("gone")) -- a topic nobody describes
            assert.are.same({ "done", "escape", "unknown" }, log)
        end)

        it("closes on a press beside it, over the window it covers", function()
            require("vendor.wowui-harness.input").Fire(open().overlay, "OnMouseDown", "LeftButton")
            assert.are.same({ "outside" }, log)
        end)

        it("writes nowhere", function()
            local topics = { ["field:x.up"] = UP, ["obj:x"] = OBJ }
            C.sealed(function()
                local dlg = open()
                W.hyperlink("Click", last(dlg).fs, 1)
                dlg:Close()
            end, { host }, { topics = topics, up = UP, obj = OBJ })
        end)
    end)
end)
