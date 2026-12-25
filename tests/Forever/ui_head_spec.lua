-- tests/Forever/ui_head_spec.lua (SOFT-HEAD, owner 2026-12-24: "the header doesn't have the border from the window extended"): under the
-- editors the options window is dark up to its metal, beside its title plate too, and its frame goes back to AceGUI's pool as it came.
local priorities = require("Forever.helpers.priority_editor")
local render = require("vendor.wowui-harness.render")

local METAL = 11.43 -- UI-DialogBox-Border's inner end (helpers/layout_checks.lua)
local GAME = { 0, 1, 0 } -- what stands behind the window

describe("the options window's head under a filled dialog", function()
    local P, W, K, host
    before_each(function()
        P = priorities.client({ size = { 800, 608 } })
        W, K, host = P.W, P.K, P.host
    end)
    after_each(function()
        assert.are.same({}, P.H.errors)
    end)

    -- what is filled at (x, y) of the window, from the back: its colour, and what it is
    local function fills(x, y)
        local out = {}
        local at = W.rect(host)
        x, y = at.left + x, at.top + y
        for i, o in ipairs(W.host.frames) do
            local kind = rawget(o, "__kind") or rawget(o, "__stub")
            local bd, inset = kind ~= "Texture" and W.PF.Backdrop(o), { left = 0, right = 0, top = 0, bottom = 0 }
            local c = kind == "Texture" and W.PF.LastCall(o, "SetColorTexture") or bd and bd.color
            if o == host then
                c, inset = { 0, 0, 0, 0.6 }, bd.insets -- the client's file is not solid (owner's 18.png)
            end
            if c and o:IsVisible() then
                local ok, r = pcall(W.rect, o)
                local f = kind == "Texture" and rawget(o, "__parent") or o
                if
                    ok
                    and x > r.left + inset.left
                    and x < r.right - inset.right
                    and y > r.top + inset.top
                    and y < r.bottom - inset.bottom
                then
                    local layer = kind == "Texture" and rawget(o, "__layer") or "BACKGROUND"
                    local z = f:GetFrameLevel() * 1e4 + render.LAYERS[layer] * 1e2 + W.PF.Sublevel(o)
                    out[#out + 1] = { c = c, z = z + i / 1e6, o = o, f = f, layer = layer }
                end
            end
        end
        table.sort(out, function(a, b)
            return a.z < b.z
        end)
        return out
    end
    local function colour(x, y)
        local c = { GAME[1], GAME[2], GAME[3] }
        for _, f in ipairs(fills(x, y)) do
            local a = f.c[4] or 1
            for i = 1, 3 do
                c[i] = c[i] * (1 - a) + f.c[i] * a
            end
        end
        return ("%.3f %.3f %.3f"):format(c[1], c[2], c[3])
    end

    -- one surface from the metal to the sheet's head, on both sides of the plate; `dark`: under a question's shade
    local function whole(what, dark)
        local bg, k = K.Color("bg"), dark and 0.4 or 1
        local want = ("%.3f %.3f %.3f"):format(bg[1] * k, bg[2] * k, bg[3] * k)
        local at, w = W.rect(host), host:GetWidth()
        local plate = W.rect(P.window.titlebg)
        local left, right = plate.left - 30 - at.left, plate.right + 30 - at.left -- its two end pieces
        for _, x in ipairs({ METAL + 0.1, 14, 60, left - 1, right + 1, w - 60, w - 14, w - METAL - 0.1 }) do
            for _, y in ipairs({ METAL + 0.1, 13, 20, 26.9, 27.1, 31 }) do
                assert.are.equal(want, colour(x, y), ("%s: at %.1f, %.1f"):format(what, x, y))
            end
        end
        -- behind the plate it is dark too, and nothing of ours is on the plate or on the metal
        for _, p in ipairs({ { w / 2, 20 }, { left + 10, 20 }, { 200, 9 }, { 9, 200 }, { w - 9, 200 } }) do
            local over = fills(p[1], p[2])
            for _, f in ipairs(over) do
                assert.is_true(f.f == host and f.layer == "BACKGROUND", what .. ": over the metal or the plate")
            end
        end
    end

    -- all that is on the window's own frame
    local function own()
        local out = {}
        for _, o in ipairs(W.host.frames) do
            if rawget(o, "__parent") == host then
                out[o] = true
            end
        end
        return out
    end
    -- as it was before, and what was of ours there is nowhere: hidden and without a place
    local function clean(before, during, what)
        assert.are.same(before, own(), what)
        for o in pairs(during) do
            if not before[o] then
                assert.is_false(o:IsShown(), what)
                assert.are.equal(0, #(rawget(o, "__points") or {}), what)
            end
        end
    end
    local function open()
        P.priority("Arms (wowsims.com)")
        P.choose(3)
        W.settle()
    end

    it("is dark up to the metal, whole at every size of the window", function()
        open()
        whole("Edit Priority")
        host:SetSize(1000, 700)
        P.wait(1)
        whole("larger")
    end)

    it("stays so with a window, a question or a search over it, and after they close in any order", function()
        open()
        P.v:OpenEntry(P.v.m.selected)
        W.settle()
        whole("Edit Entry")
        local entry = P.dlg.children[1]
        entry.view:OpenConditions("criteria")
        W.settle()
        whole("Edit Conditions")
        local conditions = entry.children[1]
        for _, over in ipairs({ P.dlg, conditions }) do
            if over == P.dlg then
                entry:Close()
                W.settle()
                whole("Edit Entry closed with one over it")
            else
                P.v:OpenEntry(P.v.m.selected)
                W.settle()
                P.dlg.children[1].view:OpenConditions("criteria")
                W.settle()
                over = P.dlg.children[1].children[1]
            end
            local ask = K.Prompt.Open({ title = "Name", choices = { { key = "ok", text = "OK" } }, parent = over })
            W.settle()
            whole("a question", true)
            local more = K.Prompt.Open({ title = "Sure?", choices = { { key = "ok", text = "OK" } }, parent = ask })
            W.settle()
            whole("a question over it", true)
            more:Close()
            whole("the second closed", true)
            ask:Press("ok")
            whole("a question answered")
            local search = K.SearchDialog.Open({
                title = "Search",
                parent = over,
                groups = {},
                getGroups = function()
                    return {}
                end,
            })
            W.settle()
            whole("a search", true)
            search:Close()
            whole("a search closed")
            assert.is_nil(K.Dialog.Open({
                title = "Broken",
                parent = over,
                build = function()
                    error("not built")
                end,
            }))
            assert.are.equal(1, #P.H.errors)
            P.H.errors[1] = nil
            whole("one that failed to open")
        end
    end)

    it("leaves nothing on the window's frame, however it closes, the second time too", function()
        local before = own()
        local function nested()
            P.v:OpenEntry(P.v.m.selected)
            W.settle()
            P.dlg.children[1].view:OpenConditions("criteria")
            W.settle()
        end
        for what, close in pairs({
            cancelled = function()
                P.press("cancel", P.dlg)
            end,
            accepted = function()
                P.press("accept", P.dlg)
            end,
            ["closed under two others"] = function()
                nested()
                P.dlg:Close()
            end,
            ["the window hidden"] = function()
                nested()
                P.window:Hide()
                P.window:Show()
            end,
        }) do
            for _ = 1, 2 do
                open()
                local during = own()
                assert.are_not.same(before, during)
                close()
                W.settle()
                clean(before, during, what)
            end
        end
        for _, fails in ipairs({ "build", "tools" }) do -- caught by the dialog, and not
            pcall(K.Dialog.Open, {
                title = "Broken",
                parent = host,
                fill = true,
                [fails] = function()
                    error("not built")
                end,
            })
            P.H.errors[1] = nil
            for o in pairs(own()) do -- a dialog nobody could close leaves its own hidden cover
                assert.is_true(before[o] or not o:IsShown(), fails)
            end
        end
    end)

    it("an open dialog when AceGUI takes the window back: its next user gets it as it was made", function()
        local before = own()
        open()
        local during = own()
        P.G.AceGUI:Release(P.window)
        W.settle()
        clean(before, during, "released")
    end)

    it("a question straight over the window draws nothing on its frame", function()
        local before = own()
        local ask = K.Prompt.Open({ title = "Name", choices = { { key = "ok", text = "OK" } }, parent = host })
        W.settle()
        for o in pairs(own()) do
            assert.is_true(before[o] or o == ask.overlay)
        end
        ask:Close()
        assert.are.same(before, own())
    end)
end)
