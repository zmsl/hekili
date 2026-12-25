-- tests/Forever/ui_kit_border_spec.lua (BEVEL): the one border every box of the kit has: the client's art in eight pieces, its
-- colour the state; no line of one colour round anything.
local border = require("Forever.helpers.border")
local contract = require("Forever.helpers.kit_contract")
local priorities = require("Forever.helpers.priority_editor")
local alloc = require("Game.State.helpers.alloc")

describe("the kit's one border", function()
    local files -- what each texture was given last: the fixture keeps no SetTexture
    local function record(W)
        files = {}
        W.set("SetTexture", function(t, file)
            files[t] = file
        end)
    end

    describe("on a frame", function()
        local C, W, K, f, p
        before_each(function()
            C = contract.new()
            W, K = C.W, C.K
            record(W)
            f = C.env.CreateFrame("Frame", nil, C.env.UIParent)
            f:SetPoint("TOPLEFT")
            f:SetSize(200, 60)
            p = K.NewBorder(f)
        end)
        after_each(function()
            assert.are.same({}, C.H.errors)
        end)

        it("is eight pieces of the client's art that meet, whatever the box and the client's pixel", function()
            assert.are.equal(0, #p) -- no texture before it is drawn
            local look = K.Theme.border
            for _, px in ipairs({ 1, 0.7111 }) do
                K.px = px
                for _, size in ipairs({ { 24, 24 }, { 60, 18 }, { 150, 32 }, { 12, 10 } }) do
                    local w, h, area = size[1], size[2], 0
                    K.DrawBorder(p, w, h, "line", 5, 3)
                    assert.are.equal(8, #p)
                    local o, side, seen = W.rect(f), nil, {}
                    for i, t in ipairs(p) do
                        assert.are.equal(look.file, files[t])
                        if t:IsShown() then
                            local r = W.rect(t)
                            side = side or r.width
                            area = area + r.width * r.height
                            for _, q in ipairs(seen) do -- none lies on another
                                local wide = math.min(q.right, r.right) - math.max(q.left, r.left)
                                local high = math.min(q.bottom, r.bottom) - math.max(q.top, r.top)
                                assert.is_true(wide < 0.01 or high < 0.01, ("%d of %dx%d at %g"):format(i, w, h, px))
                            end
                            seen[#seen + 1] = r
                            local out = r.right <= o.left + 5 + side + 0.01 or r.left >= o.left + 5 + w - side - 0.01
                            out = out or r.bottom <= o.top + 3 + side + 0.01 or r.top >= o.top + 3 + h - side - 0.01
                            assert.is_true(out, i) -- nor in the middle
                            assert.is_true(r.left >= o.left + 5 - 0.01 and r.right <= o.left + 5 + w + 0.01, i)
                            assert.is_true(r.top >= o.top + 3 - 0.01 and r.bottom <= o.top + 3 + h + 0.01, i)
                        end
                    end
                    assert.is_true(side <= look.size and 2 * side <= math.min(w, h) + 0.01)
                    assert.is_true(math.abs(side / px - math.floor(side / px + 0.5)) < 0.01) -- whole pixels
                    local ring = w * h - (w - 2 * side) * (h - 2 * side) -- all round, no gap and nothing twice
                    assert.is_true(math.abs(ring - area) < 0.01, w .. "x" .. h)
                end
            end
        end)

        it("the pencil comes without its own frame, cut in its place in the file; the next picture is whole", function()
            C.H.ns.Facade.C_Texture.GetAtlasInfo = function(name) -- the client's own (UiTextureAtlasMember 1.60.1.70707)
                local at =
                    { file = 5551744, leftTexCoord = 0.5, rightTexCoord = 0.75, topTexCoord = 0, bottomTexCoord = 0.5 }
                return name == "Pencil-Icon" and at or nil
            end
            local icon = C.env.LibStub("AceGUI-3.0"):Create("HekiliKitIcon")
            icon:SetOptions(K.Pencil())
            assert.are.equal(5551744, files[icon.tex])
            for i, want in ipairs({ 0.5 + 0.25 / 6, 0.75 - 0.25 / 6, 0.5 / 6, 0.5 - 0.5 / 6 }) do
                assert.is_true(math.abs(want - W.PF.LastCall(icon.tex, "SetTexCoord")[i]) < 1e-9)
            end
            local reset
            W.set("SetAtlas", function(_, _, _, _, all)
                reset = all
            end)
            icon:SetIcon("common-icon-redx")
            assert.is_true(reset)
        end)

        it("shows the state by its colour, and hides whole", function()
            for _, token in ipairs({ "line", "quiet", "gold", "link", "bad", "good" }) do
                K.DrawBorder(p, 60, 24, token)
                assert.are.equal(token, border.token(K, W.PF, p))
            end
            K.DrawBorder(p)
            assert.is_nil(border.token(K, W.PF, p))
            K.DrawBorder(p, 60, 24, "gold")
            assert.are.equal("gold", border.token(K, W.PF, p))
        end)

        it("goes to another frame whole: hidden, no piece held by a point of the old one", function()
            K.DrawBorder(p, 60, 24, "gold")
            local other = C.env.CreateFrame("Frame", nil, C.env.UIParent)
            K.MoveBorder(p, other)
            for i = 1, 8 do
                assert.are.equal(other, rawget(p[i], "__parent"))
                assert.are.equal(0, #(rawget(p[i], "__points") or {}))
                assert.is_false(p[i]:IsShown())
            end
        end)

        it("does nothing when nothing changed: no texture, no call, no memory", function()
            K.DrawBorder(p, 60, 24, "line")
            local frames, calls = #C.H.frames, #p[1].__calls
            assert.are.equal(
                0,
                alloc.bytes(function()
                    K.DrawBorder(p, 60, 24, "line")
                end, 200)
            )
            assert.are.same({ frames, calls }, { #C.H.frames, #p[1].__calls })
        end)

        it("an inside is black over its ground, never a colour; a fade runs into what both come to", function()
            local t, low = f:CreateTexture(nil, "BACKGROUND"), nil
            W.set("SetGradient", function(_, _, from)
                low = from
            end)
            for kind, much in pairs({ text = 0.5, quiet = 0.35 }) do
                K.LayInside(t, kind, f)
                local c = W.PF.LastCall(t, "SetColorTexture")
                assert.are.same({ 0, 0, 0, much }, { c[1], c[2], c[3], c[4] })
                assert.are.equal(196, W.rect(t).width) -- under the border's line
                local fade = K.NewFade(f)
                for _, ground in ipairs({ "bg", "card", "box" }) do
                    K.PlaceFade(fade, f, 100, 12, ground, kind)
                    for i, name in ipairs({ "r", "g", "b" }) do
                        assert.is_true(math.abs(low[name] - K.Color(ground)[i] * (1 - much)) < 1e-9, ground)
                    end
                end
            end
            local panel, bg = K.Theme.backdrop.panel.color, K.Color("bg")
            for i, c in ipairs(K.Color("card")) do -- the card's inside is the panel's, over the sheet
                assert.is_true(math.abs(c - panel[i] * panel[4] - bg[i] * (1 - panel[4])) < 1e-9)
            end
        end)

        describe("of a control", function()
            local page
            before_each(function()
                page = C.AceGUI:Create("HekiliKitPage")
                page.frame:SetParent(C.host(400, 300))
                page.frame:SetPoint("TOPLEFT")
                page.frame:Show()
            end)
            local function make(kind)
                local w = C.AceGUI:Create(kind)
                page:AddChild(w)
                return w
            end

            it(
                "off wins over wrong, wrong over the player's keys: a text box, a code box and a flat list alike",
                function()
                    local input = make("HekiliKitInput")
                    input:SetOptions({
                        value = "bad",
                        validate = function()
                            return false, "Wrong."
                        end,
                    })
                    local code = make("HekiliKitCode")
                    code:SetOptions({ text = "up" })
                    local list = make("HekiliKitChoice")
                    list:SetBare(true)
                    list:SetLook("quiet")
                    list:SetList({ a = "A" })
                    page:SetWidth(400)
                    W.settle()
                    input:Focus()
                    assert.are.equal("bad", border.token(K, W.PF, input.edges))
                    input:SetDisabled(true)
                    assert.are.equal("quiet", border.token(K, W.PF, input.edges))
                    code:Focus()
                    assert.are.equal("link", border.token(K, W.PF, code.edges))
                    code:SetReadOnly(true)
                    assert.are.equal("quiet", border.token(K, W.PF, code.edges))
                    -- at once, not with the next layout
                    local face = list.under.edges
                    assert.are.equal("line", border.token(K, W.PF, face))
                    list:SetIssue("Wrong.")
                    assert.are.equal("bad", border.token(K, W.PF, face))
                    list:SetDisabled(true)
                    assert.are.equal("quiet", border.token(K, W.PF, face))
                    list:SetDisabled(false)
                    assert.are.equal("bad", border.token(K, W.PF, face))
                    list:SetIssue(nil)
                    assert.are.equal("line", border.token(K, W.PF, face))
                end
            )
        end)
    end)

    describe("in the windows", function()
        local P, W, K, all
        before_each(function()
            all = {}
            P = priorities.client({
                size = { 800, 608 },
                prepare = function(H) -- every border made: most controls come from the pool, made before this window
                    local new = H.ns.UIKit.NewBorder
                    function H.ns.UIKit.NewBorder(f)
                        local p = new(f)
                        all[p] = true
                        return p
                    end
                end,
            })
            W, K = P.W, P.K
            record(W)
            P.priority("Arms (wowsims.com)")
            P.choose(3)
            W.settle()
        end)
        after_each(function()
            assert.are.same({}, P.H.errors)
        end)

        -- the borders in view
        local function shown()
            local out = {}
            for p in pairs(all) do
                out[#out + 1] = p.color and p.frame:IsVisible() and p or nil
            end
            return out
        end

        -- a frame with a line of one colour along each of its four sides
        local function outlined()
            local sides, out = {}, {}
            for _, o in ipairs(P.H.frames) do
                if rawget(o, "__kind") == "Texture" and o:IsVisible() and W.PF.LastCall(o, "SetColorTexture") then
                    local ok, r = pcall(W.rect, o)
                    local f = rawget(o, "__parent")
                    if ok and math.min(r.width, r.height) <= 2 and math.max(r.width, r.height) > 6 then
                        sides[f] = (sides[f] or 0) + 1
                        out[#out + 1] = sides[f] == 4 and f or nil
                    end
                end
            end
            return #out
        end

        it("every box has it; nothing is outlined by a thin line", function()
            assert.is_true(#shown() > 8, #shown()) -- rows, the pill, the switch; a button is the client's
            assert.are.equal(0, outlined())
            P.v:OpenEntry(P.v.m.selected)
            W.settle()
            assert.are.equal(0, outlined())
        end)

        it("a row costs eight textures, one without a box none", function()
            local rows, bare = 0, 0
            local function count()
                for _, f in ipairs(P.H.frames) do
                    local row = rawget(f, "cells") and rawget(f, "row")
                    if row and f:IsVisible() and row.bare then
                        bare = bare + 1
                        assert.is_true(not f.edges or border.token(K, W.PF, f.edges) == nil)
                    elseif row and f:IsVisible() and f.edges and f.edges.color then
                        rows = rows + 1
                        assert.are.equal(8, #f.edges)
                    end
                end
            end
            count()
            P.v:OpenEntry(P.v.m.selected)
            W.settle()
            count()
            assert.is_true(rows > 5 and bare > 0, rows .. " " .. bare)
            local frames = #P.H.frames
            K.RelayoutAll()
            assert.are.equal(frames, #P.H.frames)
        end)

        it("a text to read has its dark under its own line, no square behind it", function()
            local function look(what)
                local read = 0
                for _, p in ipairs(shown()) do
                    assert.is_nil(border.square(W, p), what)
                    local w = p.frame:GetParent().obj
                    if w and w.type == "HekiliKitCode" and w.readOnly then
                        read = read + 1
                        assert.are.equal(1, rawget(w.fill, "__alpha") or 1)
                        local r, o = W.rect(w.fill), W.rect(w.box)
                        assert.are.same(
                            { 2, 2, 2, 2 },
                            { r.left - o.left, r.top - o.top, o.right - r.right, o.bottom - r.bottom }
                        )
                    end
                end
                return read
            end
            W.set("SetAlpha", function(o, a)
                rawset(o, "__alpha", a)
            end)
            P.host:SetSize(1200, 800) -- room for the text beside the checks that write it
            P.wait(1)
            assert.are.equal(0, look("Edit Priority"))
            P.v:OpenEntry(P.v.m.selected)
            W.settle()
            assert.are.equal(2, look("Edit Entry")) -- the condition, and the entry's line
            P.dlg.children[1].view:OpenConditions("criteria")
            W.settle()
            assert.are.equal(3, look("Edit Conditions"))
        end)

        it("no fill stands out of its border, no text touches it", function()
            for _, p in ipairs(shown()) do
                local f, o = p.frame, W.rect(p.frame)
                o = { left = o.left + (p.x or 0), top = o.top + (p.y or 0) }
                o.right, o.bottom = o.left + p.w, o.top + p.h
                for _, t in ipairs(P.H.frames) do
                    if rawget(t, "__parent") == f and t:IsShown() then
                        local layer, kind = rawget(t, "__layer"), rawget(t, "__kind")
                        local ok, r = pcall(W.rect, t)
                        if kind == "Texture" and layer == "BACKGROUND" and W.PF.LastCall(t, "SetColorTexture") then
                            assert.is_true(ok and r.left >= o.left + 1.9 and r.right <= o.right - 1.9)
                            assert.is_true(r.top >= o.top + 1.9 and r.bottom <= o.bottom - 1.9)
                        elseif
                            ok
                            and kind == "FontString"
                            and W.PF.JustifyH(t) ~= "CENTER"
                            and (t:GetText() or "") ~= ""
                        then
                            if r.top < o.bottom then -- not what stands under the box
                                assert.is_true(r.left >= o.left + 4 and r.right <= o.right - 4, t:GetText())
                            end
                        end
                    end
                end
            end
        end)
    end)
end)
