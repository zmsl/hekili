-- tests/Forever/ui_kit_look_spec.lua (LOOK-KIT; owner 2026-12-24: "I hate those dark text boxes and drop downs"): what the boxes of our
-- windows are filled with, read from what the client is told. A text box: half black over its ground with the Soft border. A
-- drop-down: the client's metal, or in a row full of them a quieter box. Nothing is black.
local border = require("Forever.helpers.border")
local conditions = require("Forever.helpers.condition_editor")
local contract = require("Forever.helpers.kit_contract")
local entries = require("Forever.helpers.entry_editor")

-- what lies in the box ( l, t, r, b ) of one colour, up to 3 in from its sides
local function fills(W, l, t, r, b)
    local out = {}
    for _, o in ipairs(W.host.frames) do
        local c = (rawget(o, "__kind") or rawget(o, "__stub")) == "Texture" and W.PF.LastCall(o, "SetColorTexture")
        if c and o:IsVisible() and o:GetAlpha() > 0 then
            local ok, q = pcall(W.rect, o)
            local off = ok
                and math.max(math.abs(q.left - l), math.abs(q.top - t), math.abs(q.right - r), math.abs(q.bottom - b))
            if off and off <= 3 then
                out[#out + 1] = { c[1], c[2], c[3], c[4], inset = off }
            end
        end
    end
    return out
end

describe("the boxes of the kit", function()
    local C, W, K, page
    before_each(function()
        C = contract.new()
        W, K = C.W, C.K
        W.set("SetAlpha", function(f, a)
            rawset(f, "__alpha", a)
        end)
        W.set("GetAlpha", function(f)
            return rawget(f, "__alpha") or 1
        end)
        page = C.AceGUI:Create("HekiliKitPage")
        page.frame:SetParent(C.host(400, 300))
        page.frame:SetPoint("TOPLEFT")
        page.frame:Show()
    end)
    after_each(function()
        assert.are.same({}, C.H.errors)
    end)
    local function make(kind, options)
        local w = C.AceGUI:Create(kind)
        page:AddChild(w)
        if options then
            w:SetOptions(options)
        end
        return w
    end
    local function settle()
        page:SetWidth(400)
        W.settle()
    end
    local function edges(w)
        local inner = w.search or w.box
        return border.token(K, W.PF, type(inner) == "table" and inner.type and border.on(W, inner.frame) or w.edges) -- a slider's and a grid's is a widget
    end

    -- each: its options, and the frame whose rectangle is the box
    local TEXT = {
        { "a text box", "HekiliKitInput", { value = "a" }, "box" },
        { "a cell", "HekiliKitInput", { value = "a", cell = true }, "box" },
        { "a search box", "HekiliKitInput", { value = "a", search = true }, "box" },
        { "a code box", "HekiliKitCode", { text = "up" }, "box" },
        { "a code box in a cell", "HekiliKitCode", { text = "up", cell = true }, "box" },
        { "a code box to read", "HekiliKitCode", { text = "up", cell = true, filled = true, readOnly = true }, "box" },
        { "a slider's number", "HekiliKitSlider", nil, "box" },
        { "a grid's search", "HekiliCheckGrid", nil, "search" },
    }
    for _, case in ipairs(TEXT) do
        it(case[1] .. " is half black over its ground, under the border's line", function()
            local w = make(case[2], case[3])
            if w.SetSearch then
                w:SetSearch("Search")
            end
            settle()
            local r = W.rect(w[case[4]].frame or w[case[4]])
            assert.are.same({ { 0, 0, 0, 0.5, inset = 2 } }, fills(W, r.left, r.top, r.right, r.bottom))
            assert.are.equal(case[3] and case[3].readOnly and "quiet" or "line", edges(w))
        end)
    end

    it("the box in a slider has the state of ours in its border: the player's keys, and off", function()
        local s = make("HekiliKitSlider")
        settle()
        s.box.editbox:SetFocus()
        assert.are.equal("link", edges(s))
        s:SetDisabled(true)
        assert.are.equal("quiet", edges(s))
        s:SetDisabled(false)
        assert.are.equal("line", edges(s))
        for _, side in ipairs({ "Left", "Middle", "Right" }) do -- the client's own art
            assert.are.equal(0, s.box.editbox[side]:GetAlpha())
        end
    end)

    it("an empty picture beside a box is no black square", function()
        local w = make("HekiliKitInput", {
            cell = true,
            preview = function()
                return nil
            end,
        })
        settle()
        local r = W.rect(w.previewTex)
        assert.are.same({ { 0, 0, 0, 0.5, inset = 0 } }, fills(W, r.left, r.top, r.right, r.bottom))
    end)

    describe("a drop-down", function()
        local c
        local function choice(kind)
            c = make(kind or "HekiliKitChoice")
            if not kind then
                c:SetLabel("Pick")
                c:SetList({ a = "One", b = "Two" }, { "a", "b" })
                c:SetValue("a")
                c:SetBare(true)
            else
                c:SetOptions({ label = "Pick", value = "a", items = { { key = "a", text = "One" } } })
            end
            settle()
            return c
        end
        local function ink()
            local v = W.PF.LastCall(c.faceFs, "SetTextColor")
            return { v[1], v[2], v[3] }
        end
        local function reddish()
            local seen
            for _, side in ipairs({ "Left", "Middle", "Right" }) do
                local v = W.PF.LastCall(c.dd.dropdown[side], "SetVertexColor")
                local now = v ~= nil and v[2] < 1
                assert.is_true(seen == nil or seen == now, side)
                seen = now
            end
            return seen
        end

        for _, kind in ipairs({ "HekiliKitChoice", "HekiliKitSelect" }) do
            it("is the client's metal, flush with a text box, our words at its left: " .. kind, function()
                choice(kind ~= "HekiliKitChoice" and kind or nil)
                local dd, box = W.rect(c.dd.dropdown), W.rect(c.dd.frame)
                -- in the file the metal begins 18 in and 2 down (Blizzard's template, its Left 17 over the frame)
                assert.are.same({ box.left, box.top }, { dd.left + 18, dd.top + 2 })
                assert.are.equal(box.right, dd.right - 17)
                assert.are.same({}, fills(W, box.left, box.top, box.right, box.bottom))
                local words = W.rect(c.faceFs)
                assert.are.equal(box.left + 7, words.left)
                assert.is_true(words.right <= box.right - 23 - 4) -- the arrow's button
                assert.are.same({ 0, "One" }, { c.dd.text:GetAlpha(), c.faceFs:GetText() })
            end)
        end

        it("is red with its words when wrong, dim when off, and as it was after", function()
            choice()
            assert.is_false(reddish())
            c:SetIssue("Wrong.")
            assert.are.same({ true, K.Color("bad") }, { reddish(), ink() })
            c:SetDisabled(true) -- off wins, as everywhere; the client's arrow says it
            assert.are.same({ false, K.Color("dim") }, { reddish(), ink() })
            c:SetDisabled(false)
            assert.is_true(reddish())
            c:SetIssue(nil)
            assert.are.same({ false, K.Color("text") }, { reddish(), ink() })
        end)

        it("quiet is a third black over its ground, with no metal", function()
            choice():SetLook("quiet")
            W.settle()
            local box = W.rect(c.dd.frame)
            assert.are.same({ { 0, 0, 0, 0.35, inset = 2 } }, fills(W, box.left, box.top, box.right, box.bottom))
            assert.are.equal(0, c.dd.dropdown:GetAlpha())
            c:SetLook("metal")
            W.settle()
            assert.are.same({}, fills(W, box.left, box.top, box.right, box.bottom))
        end)

        it("what the player picks shows at once", function()
            choice()
            c.dd:SetValue("b")
            c.dd:Fire("OnValueChanged", "b")
            assert.are.equal("Two", c.faceFs:GetText())
        end)
    end)

    it("a layout with nothing changed makes nothing and draws no border again; metal costs no texture", function()
        local slider, metal, quiet = make("HekiliKitSlider"), make("HekiliKitChoice"), make("HekiliKitChoice")
        quiet:SetLook("quiet")
        settle()
        local edge = border.on(W, slider.box.frame)[1]
        local frames, calls = #C.H.frames, #edge.__calls + #quiet.under.edges[1].__calls
        for _ = 1, 3 do
            K.RelayoutAll()
            W.settle()
        end
        assert.are.equal(frames, #C.H.frames)
        assert.are.equal(calls, #edge.__calls + #quiet.under.edges[1].__calls)
        for _, o in ipairs(C.H.frames) do
            local ours = (rawget(o, "__kind") or rawget(o, "__stub")) == "Texture"
                and rawget(o, "__parent") == metal.frame
            assert.is_false(ours and o:IsShown())
        end
    end)
end)

describe("in the windows", function()
    it("Edit Conditions has every operator's words whole", function()
        for _, locale in ipairs({ "enUS", "esES", "frFR" }) do
            local P = conditions.client({ size = { 800, 608 }, locale = locale })
            P.open("rage.current<=30")
            local c
            for _, row in ipairs(P.v.m:Rows()) do
                c = c or P.v.built[row.id].controls.op
            end
            for _, o in ipairs(P.v.m:Operators()) do
                local need = P.K.TextWidth(o.text, "GameFontHighlight")
                assert.is_true(c.faceFs:GetWidth() >= need, locale .. " " .. o.text)
            end
            assert.are.same({}, P.H.errors)
        end
    end)

    it("a text that is cut fades into what it really stands on", function()
        local P = entries.client({ size = { 820, 620 } })
        local W, K, low = P.W, P.K, {}
        W.set("SetGradient", function(t, _, from)
            low[t] = from
        end)
        local long = ("!buff.battle_shout.up&"):rep(40) .. "rage.current>=30"
        local asked = 0
        -- the grounds under a box: the sheet, and a card's inside over it when the box is in one
        local function look(strip)
            local g, panel = K.Color("bg"), K.Theme.backdrop.panel.color
            asked = asked + 1
            assert.is_true(strip.fade:IsShown())
            local up, on = strip.frame, false
            while up do
                local w = rawget(up, "obj")
                on = on or w ~= nil and w.style ~= nil and w.style.backdrop == "panel"
                up = rawget(up, "__parent")
            end
            for i, c in ipairs({ low[strip.fade.shade]:GetRGBA() }) do
                local ground = i < 4 and (on and panel[i] * panel[4] + g[i] * (1 - panel[4]) or g[i]) * 0.5 or 1
                assert.is_true(math.abs(c - ground) < 1e-6, i .. ": " .. c .. " on " .. ground)
            end
            return on
        end
        P.entry({ action = "overpower", enabled = true, criteria = long })
        local first = look(P.v.criteria)
        P.host:SetSize(1200, 800)
        P.wait(1)
        assert.are_not.equal(first, look(P.v.strip)) -- one in a card, one on the sheet
        P.dlg:Close()
        P.dlg = nil
        P.open(long)
        look(P.v.strip)
        assert.are.equal(3, asked)
        assert.are.same({}, P.H.errors)
    end)
end)
