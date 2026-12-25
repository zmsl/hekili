-- tests/Forever/ui_kit_red_spec.lua (1.3.0 lane LOOK-RED, owner 12-25: "not as obvious as it should be that they're buttons"): the kit's icon
-- button is the client's red button, at its own size and in all four states; what holds a state, a result block and a bare sign are none.
local art = require("Forever.helpers.stock_art")
local priorities = require("Forever.helpers.priority_editor")
local entries = require("Forever.helpers.entry_editor")

local BUTTONS = "Interface\\Buttons\\UI-Panel-Button-"
local ART = { 128, 22 / 0.6875 } -- the file's size: 80 by 22 of it are the button

describe("the kit's icon button", function()
    local P, W, K, PF, AceGUI, page
    before_each(function()
        P = entries.on(priorities.client({ size = { 800, 608 }, picture = true, locale = "enUS" }))
        W, K, PF, AceGUI = P.W, P.K, P.W.PF, P.G.AceGUI
        art.install(W)
        page = AceGUI:Create("HekiliKitPage")
        page.frame:SetPoint("TOPLEFT", P.H.env.UIParent, "TOPLEFT", 0, 0)
        page.frame:Show()
        page:SetWidth(400)
    end)
    after_each(function()
        AceGUI:Release(page)
    end)
    local function button(o)
        local w = AceGUI:Create("HekiliKitIcon")
        page:AddChild(w)
        w:SetOptions(o)
        W.settle()
        return w
    end
    local function play(w, script)
        w.frame:GetScript(script)(w.frame, "LeftButton")
    end
    -- the state whose picture the plate has; nil: no plate
    local function plate(w)
        local f, state = w.frame, nil
        for _, key in ipairs({ "Left", "Middle", "Right" }) do
            local now = f[key]:IsShown() and PF.LastCall(f[key], "SetTexture")[1]:sub(#BUTTONS + 1) or nil
            assert.is_true(key == "Left" or now == state, key)
            state = now
        end
        return state
    end
    local function ink(fs)
        return { unpack(PF.LastCall(fs, "SetTextColor"), 1, 3) }
    end
    local function near(a, b, what)
        assert.is_true(math.abs(a - b) < 0.01, ("%s: %s, not %s"):format(what, a, b))
    end
    local SIGN = { icon = "common-icon-redx", size = 14, boxed = true }
    local function with(o, more)
        local out = {}
        for _, t in ipairs({ o, more }) do
            for k, v in pairs(t) do
                out[k] = v
            end
        end
        return out
    end

    it("the plate is the box: its corners whole and of one scale, however small or high; words too", function()
        for _, o in ipairs({ { hit = 22 }, { hit = 24 }, { hit = 26 }, { hit = 32 }, { hit = 24, label = "Add Check" } }) do
            local w = button(with(SIGN, o))
            local f, r = w.frame, W.rect(w.frame)
            local left, middle, right = W.rect(f.Left), W.rect(f.Middle), W.rect(f.Right)
            near(left.left, r.left, "left")
            near(right.right, r.right, "right")
            near(middle.left, left.right, "no gap at the left")
            near(right.left, middle.right, "no gap at the right")
            assert.is_true(middle.width >= -0.01, "the ends lie over each other")
            for _, piece in ipairs({ left, middle, right }) do
                near(piece.top, r.top, "top")
                near(piece.bottom, r.bottom, "bottom")
            end
            for side, at in pairs({ Left = { 1, 0 }, Right = { 2, 0.625 } }) do
                local c = PF.LastCall(f[side], "SetTexCoord")
                near(c[at[1]], at[2], side .. "'s outer edge")
                near(c[3], 0, "top edge")
                near(c[4], 0.6875, "bottom edge")
                near(
                    W.rect(f[side]).width / ((c[2] - c[1]) * ART[1]),
                    r.height / 22,
                    side .. " is as wide as it is high"
                )
                assert.is_true((c[2] - c[1]) * ART[1] >= 6, "the corner is in it") -- its curve ends 5 in
            end
        end
    end)

    it(
        "up, under the pointer, down, off: the client's pictures; words gold, white, grey; the sign goes down too",
        function()
            local w = button(with(SIGN, { label = "Add" }))
            local words = button({ text = "…", boxed = true, hit = 26 })
            local function at(region, of)
                local r, b = W.rect(region), W.rect(of.frame)
                return { r.left - b.left, r.top - b.top }
            end
            local sign, dots = at(w.tex, w), at(words.fs, words)
            for _, b in ipairs({ w, words }) do
                local fs = b == w and b.labelFs or b.fs
                assert.are.equal("Up", plate(b))
                assert.are.same(K.Color("gold"), ink(fs))
                play(b, "OnEnter")
                assert.are.same({ 1, 1, 1 }, ink(fs))
                assert.are.equal("Up", plate(b))
                assert.is_true(rawget(b.frame.light, "__alpha") == 1 and not b.hl:IsShown())
                play(b, "OnMouseDown")
                assert.are.equal("Down", plate(b))
            end
            assert.are.same({ sign[1] + 1, sign[2] + 1 }, at(w.tex, w)) -- as far as the client moves a button's words
            assert.are.same({ dots[1] + 1, dots[2] + 1 }, at(words.fs, words))
            for _, b in ipairs({ w, words }) do
                local fs = b == w and b.labelFs or b.fs
                play(b, "OnMouseUp")
                assert.are.equal("Up", plate(b))
                play(b, "OnLeave")
                assert.are.same(K.Color("gold"), ink(fs))
                b:SetDisabled(true, "why")
                assert.are.equal("Disabled", plate(b))
                assert.are.same({ 0.5, 0.5, 0.5 }, ink(fs))
                play(b, "OnEnter") -- its tooltip still shows
                play(b, "OnMouseDown")
                assert.are.equal("Disabled", plate(b))
                assert.are.same({ 0.5, 0.5, 0.5 }, ink(fs))
            end
            assert.is_true(PF.Desaturated(w.tex))
            assert.are.same({ sign, dots }, { at(w.tex, w), at(words.fs, words) })
            w:SetDisabled(false)
            assert.are.equal("Up", plate(w))
            assert.is_false(PF.Desaturated(w.tex) or false)
        end
    )

    it("hidden, switched off or given back while it is pressed: up again, for its next user too", function()
        local w = button(SIGN)
        local home = W.rect(w.tex).left
        for _, how in ipairs({ "hide", "off" }) do
            play(w, "OnMouseDown")
            assert.are.equal(home + 1, W.rect(w.tex).left)
            if how == "hide" then
                w.frame:Hide()
                w.frame:Show()
                play(w, "OnShow")
            else
                w:SetDisabled(true)
                w:SetDisabled(false)
            end
            assert.are.same({ "Up", home }, { plate(w), W.rect(w.tex).left }, how)
        end
        play(w, "OnEnter")
        play(w, "OnMouseDown")
        page:ReleaseChildren()
        local again = AceGUI:Create("HekiliKitIcon")
        assert.is_true(again == w)
        page:AddChild(again)
        assert.is_nil(plate(again)) -- a bare sign
        again:SetOptions({ text = "x", boxed = true })
        play(again, "OnShow")
        W.settle()
        assert.are.equal("Up", plate(again))
        assert.are.same(K.Color("gold"), ink(again.fs))
    end)

    it("what holds a state keeps the flat box, gold while it is on; a block and a bare sign have no plate", function()
        for _, on in ipairs({ true, false }) do
            local w = button({ text = "Not", boxed = true, on = on })
            assert.is_nil(plate(w))
            assert.is_true(w.bg:IsShown() and w.hl:IsShown())
            assert.are.equal(8, #w.edges)
            assert.are.equal(on and "gold" or "line", w.edges.color)
            assert.are.equal(0, rawget(w.frame.light, "__alpha"))
            play(w, "OnEnter")
            play(w, "OnMouseDown")
            assert.is_nil(plate(w))
            assert.are.same(K.Color(on and "gold" or "dim"), ink(w.fs))
            near(
                (W.rect(w.fs).left + W.rect(w.fs).right) / 2,
                W.rect(w.frame).left + w.frame:GetWidth() / 2,
                "it stays"
            )
        end
        local block = button({ icon = "common-icon-checkmark", boxed = true, on = false, fill = "good" })
        assert.is_nil(plate(block))
        assert.is_nil(block.edges.color)
        assert.is_nil(plate(button({ icon = "common-icon-redx", size = 20 })))
        assert.are.equal("Up", plate(button({ text = "x", boxed = true }))) -- and a pooled one is a button again
    end)

    it(
        "in the three windows every action button is red, what holds a state is not, and no two lie over each other",
        function()
            local function boxes(root)
                local red, flat, seen = {}, {}, {}
                local function walk(w)
                    for _, c in ipairs(w and w.children or {}) do
                        if c.frame:IsVisible() and not seen[c] then
                            seen[c] = true
                            if c.type == "HekiliKitIcon" and c.boxed and not c.fill then
                                local list = plate(c) and red or flat
                                list[#list + 1] = c
                            end
                            walk(c)
                        end
                    end
                    if w and w.details then
                        for _, d in pairs(w.details) do
                            walk(d)
                        end
                    end
                end
                for _, part in ipairs({ root.head, root.body, root.foot }) do
                    walk(part)
                end
                for i, a in ipairs(red) do
                    local r = W.rect(a.frame)
                    for j = i + 1, #red do
                        local q = W.rect(red[j].frame)
                        local apart = r.right <= q.left + 0.01
                            or q.right <= r.left + 0.01
                            or r.bottom <= q.top + 0.01
                            or q.bottom <= r.top + 0.01
                        assert.is_true(
                            apart,
                            ("%s over %s: %s %s / %s %s"):format(
                                tostring(a.atlas or a.fs:GetText()),
                                tostring(red[j].atlas or red[j].fs:GetText()),
                                r.left,
                                r.top,
                                q.left,
                                q.top
                            )
                        )
                    end
                end
                return red, flat
            end
            P.priority("Arms (wowsims.com)")
            W.settle()
            local red, flat = boxes(P.dlg)
            assert.is_true(#red > 0)
            assert.are.equal(0, #flat)
            P.dlg:Close()
            P.entry({ action = "overpower", enabled = true, criteria = "rage>30", cycle_targets = 1 })
            W.settle()
            red, flat = boxes(P.dlg)
            assert.is_true(#red >= 3, #red) -- "…", Edit Conditions..., Add Modifier
            assert.are.equal(0, #flat)
            for _, w in ipairs(red) do
                assert.is_nil((w.fs:GetText() or ""):find("|c", 1, true), w.fs:GetText()) -- a colour of its own would stay in every state
            end
            P.dlg:Close()
            P.open("!buff.battle_shout.up&rage>30")
            W.settle()
            red, flat = boxes(P.dlg)
            assert.is_true(#red > 2, #red)
            assert.are.equal(3, #flat) -- the Not of the group and of its two checks
            for _, w in ipairs(flat) do
                assert.are.equal(P.words["not"] or w.fs:GetText(), w.fs:GetText())
            end
            P.dlg:Close()
            P.dlg = nil
        end
    )
end)
