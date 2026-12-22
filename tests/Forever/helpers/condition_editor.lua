-- tests/Forever/helpers/condition_editor.lua (L2409 lane E1V): the real Edit Conditions window in a headless client, worked
-- as a player works it: by the mouse on what is on the screen, and by keys only in a box that has them. Rows and buttons
-- are found by the condition's own text and by the words' keys, so one task runs in every language.
local gallery = require("Forever.helpers.layout_gallery")
local L = require("Forever.helpers.layout_checks")
local picture = require("Forever.helpers.picture")
local input = require("vendor.wowui-harness.input")

local M = {}

--- P = a player with the client `o.locale`; o as layout_gallery.open's.
function M.client(o)
    if o.picture then
        o.spells = picture.SPELLS
        function o.prepare(H, W)
            H.env.RAGE, H.env.HEALTH = "Rage", "Health" -- the client's own words (GlobalStrings)
            picture.prepare(H, W, type(o.picture) == "string" and o.picture or nil)
        end
    end
    local G = gallery.open(o)
    local H, W, K = G.H, G.W, G.K
    local ns = H.ns
    local P = { G = G, H = H, W = W, K = K, ns = ns, E = ns.AplEditor, Apl = ns.Apl, words = ns.AplInput.Strings() }
    P.host = H.env.CreateFrame("Frame", nil, H.env.UIParent)
    P.host:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 0, 0)
    local size = o.size or { 800, 608 }
    P.host:SetSize(size[1], size[2])
    P.host:Show()
    P.names = ns.AplInput.Names(H.Hekili.State.spec.id, {})
    if not o.gallery then
        K.GalleryClose()
    end

    --- Opens the window on `text`; more = other fields of its input. P.done: what the callbacks said, in order.
    function P.open(text, more)
        if P.dlg then
            P.dlg:Close() -- a test that failed left it
        end
        P.done = {}
        local i = {
            title = P.words.edit_conditions,
            text = text,
            contract = ns.Apl,
            names = P.names,
            strings = P.words,
            pack = ns.AplInput.CodePack(ns.Apl, P.names),
            info = ns.AplInput.Info(ns.Apl, P.names),
            parent = P.host,
            onAccept = function(r)
                P.done[#P.done + 1] = r
            end,
            onCancel = function(how)
                P.done[#P.done + 1] = how
            end,
        }
        for k, v in pairs(more or {}) do
            i[k] = v
        end
        P.dlg = P.E.EditConditions.Open(i)
        P.v = P.dlg and P.dlg.view
        W.settle()
        P.fine()
        return P.dlg
    end

    --- `seconds` go by.
    function P.wait(seconds)
        H.ctl.now = H.ctl.now + seconds
        H.RunTimers(H.ctl.now)
        W.settle()
        P.fine()
    end

    function P.fine()
        assert(#H.errors == 0, H.errors[1])
    end

    local function press(frame)
        assert(frame:IsVisible(), "nobody can see it")
        local box = W.focus and W.focus() -- the client takes the keys from a box at a click elsewhere
        if box and box ~= frame then
            box:ClearFocus()
        end
        input.Click(frame)
        W.settle()
        P.fine()
    end

    --- The list's frame of the row whose text is `expr` (the n-th such), or the root for "all".
    function P.row(expr, n)
        n = n or 1
        for _, row in ipairs(P.v.m:Rows()) do
            if row.expr == expr or expr == "all" then
                n = n - 1
                if n == 0 then
                    for _, f in ipairs(P.v.list.frames) do
                        if f:IsShown() and f.row and f.row.key == row.id then
                            return f, row
                        end
                    end
                end
            end
        end
        error("no row " .. expr)
    end

    function P.pick(expr, n)
        press(P.row(expr, n))
    end

    --- The button with the word `key` in the window or the dialog over it.
    function P.button(key, root)
        local text = P.words[key] or key
        local function look(w)
            if w.type == "HekiliKitButton" and w.button.text:GetText() == text and w.frame:IsVisible() then
                return w
            end
            for _, c in ipairs(w.children or {}) do
                local b = look(c)
                if b then
                    return b
                end
            end
        end
        root = root or P.dlg.children[#P.dlg.children] or P.dlg
        return look(root.foot) or look(root.body)
    end
    function P.press(key, root)
        local b = assert(P.button(key, root), "no button " .. key)
        assert(not b.disabled, key .. " is off") -- the harness clicks a button that is off too
        press(b.button.frame)
    end

    --- Picks the entry `key` in the drop-down `column` of the row `expr`.
    function P.choose(expr, column, key)
        local c = assert(P.controls(expr)[column], "no control in " .. column)
        assert(not c.disabled, column .. " is off")
        press(c.dd.button_cover)
        for _, it in c.dd.pullout:IterateItems() do
            if it.userdata.value == key then
                press(it.frame)
                return
            end
        end
        error("no entry " .. tostring(key))
    end

    --- The controls of the row whose text is `expr`.
    function P.controls(expr)
        local _, row = P.row(expr)
        return P.v.built[row.id].controls
    end

    --- Clicks into the box `column` of the row `expr`, writes `text` over what is there; how: "enter" (nil), "escape" or "stay".
    function P.type(expr, column, text, how)
        local e = (column == "code" and P.v.code or P.controls(expr)[column]).edit
        e:SetFocus()
        e:HighlightText()
        e:SetText("")
        W.type(text)
        if how ~= "stay" then
            W.key(how == "escape" and "ESCAPE" or "ENTER")
        end
        W.settle()
        P.fine()
    end

    --- The list of the search `dlg`.
    function P.searchList(dlg)
        return L.find(dlg.body, function(w)
            return w.type == "HekiliKitList"
        end)
    end

    function P.searchBox(dlg)
        return L.find(dlg.body, function(w)
            return w.type == "HekiliKitInput"
        end)
    end

    --- The Not of the row `expr`.
    function P.reverse(expr)
        press(P.controls(expr).no.frame)
    end

    function P.view(key)
        for _, b in ipairs(P.v.views.buttons) do
            if b.key == key then
                press(b)
            end
        end
    end

    --- The Summary's text as it is on the screen, without colours.
    function P.said()
        local out = {}
        for i, t in ipairs(P.v.summary.lines) do
            out[i] = t.frame:IsVisible() and t.fs:GetText() or ""
        end
        return (table.concat(out, "\n"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"))
    end
    P.press_ = press
    return P
end

return M
