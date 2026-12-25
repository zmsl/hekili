-- tests/Forever/ui_kit_border_spec.lua (BEVEL): the one border every box of the kit has: the client's art in eight pieces, its
-- colour the state, its style the gallery's choice; no line of one colour round anything.
local border = require("Forever.helpers.border")
local contract = require("Forever.helpers.kit_contract")
local priorities = require("Forever.helpers.priority_editor")
local alloc = require("Game.State.helpers.alloc")

-- the client's own (UiTextureAtlasMember 1.60.1.70707): file, size, place in it
local ATLASES = {
    ["Pencil-Icon"] = { file = 5551744, width = 30, height = 29 },
    ["tutorial-card-frame"] = { file = 7577153, width = 46, height = 45 },
    ["common-dropdown-textholder"] = { file = 5390329, width = 54, height = 41 },
}

local function atlases(ns, there)
    local old = ns.Facade.C_Texture.GetAtlasInfo
    ns.Facade.C_Texture.GetAtlasInfo = function(name)
        local a = ATLASES[name]
        if a and there then
            return {
                file = a.file,
                width = a.width,
                height = a.height,
                leftTexCoord = 0.5,
                rightTexCoord = 0.75,
                topTexCoord = 0,
                bottomTexCoord = 0.5,
            }
        end
        return not a and old and old(name) or nil
    end
end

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
            atlases(C.H.ns, true)
            f = C.env.CreateFrame("Frame", nil, C.env.UIParent)
            f:SetPoint("TOPLEFT")
            f:SetSize(200, 60)
            p = K.NewBorder(f)
        end)
        after_each(function()
            assert.are.same({}, C.H.errors)
        end)

        it("is eight pieces of the client's art that meet, whatever the box and the style", function()
            assert.are.equal("soft", K.border)
            assert.are.equal(0, #p) -- no texture before it is drawn
            for _, style in ipairs(K.Theme.border.styles) do
                K.SetBorder(style)
                local look = K.Theme.border[style]
                for _, size in ipairs({ { 24, 24 }, { 60, 18 }, { 150, 32 }, { 12, 10 } }) do
                    local w, h, area = size[1], size[2], 0
                    K.DrawBorder(p, w, h, "line", 5, 3)
                    assert.are.equal(8, #p)
                    local o, side, seen = W.rect(f), nil, {}
                    for i, t in ipairs(p) do
                        assert.are.equal(look.file or ATLASES[look.atlas].file, files[t])
                        if t:IsShown() then
                            local r = W.rect(t)
                            side = side or r.width
                            area = area + r.width * r.height
                            for _, q in ipairs(seen) do -- none lies on another
                                local wide = math.min(q.right, r.right) - math.max(q.left, r.left)
                                local high = math.min(q.bottom, r.bottom) - math.max(q.top, r.top)
                                assert.is_true(wide < 0.01 or high < 0.01, i)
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
                    local ring = w * h - (w - 2 * side) * (h - 2 * side) -- all round, no gap and nothing twice
                    assert.is_true(math.abs(ring - area) < 0.01, style .. " " .. w .. "x" .. h)
                end
            end
        end)

        it("cuts each picture by its own units", function()
            K.SetBorder("dropdown")
            K.DrawBorder(p, 60, 24, "line")
            -- the left upper corner: 6 to 14 of 54 and of 41, in a quarter and a half of the file
            local l, t, r, b = 0.5 + 0.25 * 6 / 54, 0.5 * 6 / 41, 0.5 + 0.25 * 14 / 54, 0.5 * 14 / 41
            for i, want in ipairs({ l, t, l, b, r, t, r, b }) do
                assert.is_true(math.abs(want - W.PF.LastCall(p[1], "SetTexCoord")[i]) < 1e-9)
            end
        end)

        it("the pencil comes without its own frame, cut in its place in the file; the next picture is whole", function()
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
            K.SetBorder("pencil") -- a hidden one stays so, and has the new style when it comes back
            assert.is_nil(border.token(K, W.PF, p))
            K.DrawBorder(p, 60, 24, "gold")
            assert.are.equal("gold", border.token(K, W.PF, p))
            assert.are.equal(7577153, files[p[1]])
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

        it("a client without a style's atlas keeps the first one", function()
            atlases(C.H.ns, false)
            K.SetBorder("pencil")
            K.DrawBorder(p, 60, 24, "gold")
            assert.are.equal(K.Theme.border.soft.file, files[p[1]])
        end)
    end)

    describe("in the windows", function()
        local P, W, K, all
        before_each(function()
            P = priorities.client({ size = { 800, 608 } })
            W, K = P.W, P.K
            record(W)
            atlases(P.ns, true)
            for i = 1, 20 do -- the kit's own register: most controls come from the pool, made before this window
                local name, v = debug.getupvalue(K.SetBorder, i)
                all = name == "borders" and v or all
            end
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
            assert.is_true(#shown() > 15, #shown())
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

        it("a new style is in every open window at once, and only the style changes", function()
            local before = {}
            for _, p in ipairs(shown()) do
                before[p] = { p.color, W.rect(p.frame).width, W.rect(p.frame).height }
            end
            K.SetBorder("pencil")
            local n = 0
            for p, was in pairs(before) do
                n = n + 1
                assert.are.same(was, { border.token(K, W.PF, p), W.rect(p.frame).width, W.rect(p.frame).height })
                assert.are.equal(7577153, files[p[1]])
            end
            assert.is_true(n > 15)
            P.v:OpenEntry(P.v.m.selected) -- and in one opened after it
            W.settle()
            for _, p in ipairs(shown()) do
                assert.are.equal(7577153, files[p[1]])
            end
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
