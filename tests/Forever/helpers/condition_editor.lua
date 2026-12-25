-- tests/Forever/helpers/condition_editor.lua (L2409 lane E1V): the real Edit Conditions window in a headless client, worked
-- as a player works it: by the mouse on what is on the screen, and by keys only in a box that has them. Rows and buttons
-- are found by the condition's own text and by the words' keys, so one task runs in every language.
local gallery = require("Forever.helpers.layout_gallery")
local L = require("Forever.helpers.layout_checks")
local picture = require("Forever.helpers.picture")
local input = require("vendor.wowui-harness.input")
local mouse = require("Forever.helpers.mouse")

local M = {}

--- P = a player with the client `o.locale`; o as layout_gallery.open's.
function M.client(o)
    if o.picture then
        o.spells = picture.SPELLS
        function o.prepare(H, W)
            picture.prepare(H, W, type(o.picture) == "string" and o.picture or nil)
        end
    end
    local G = gallery.open(o)
    local H, W, K = G.H, G.W, G.K
    local ns = H.ns
    local P = { G = G, H = H, W = W, K = K, ns = ns, E = ns.AplEditor, Apl = ns.Apl, words = ns.AplInput.Strings() }
    --- Whether this client has the atlas the pencil is of (Forever has it).
    function P.pencil(there)
        local info = there
            and { file = "Pencil-Icon", leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 }
        for _, C_Texture in ipairs({ H.env.C_Texture, ns.Facade.C_Texture }) do
            function C_Texture.GetAtlasInfo(name)
                return name == "Pencil-Icon" and info or nil
            end
        end
    end
    P.pencil(true)
    P.window = G.AceGUI:Create("Frame") -- the options window: its border, title, edges, corner, status bar and Close
    P.window:SetTitle("Hekili Forever Dev-1.60.1 (20261223)")
    P.host = P.window.frame
    local size = o.size or { 800, 608 }
    P.host:ClearAllPoints()
    P.host:SetPoint("TOPLEFT", H.env.UIParent, "TOPLEFT", 0, 0)
    P.host:SetSize(size[1], size[2])
    H.env.RAGE, H.env.HEALTH = "Rage", "Health" -- the client's own words (GlobalStrings)
    H.env.IsMouseButtonDown = function() -- helpers/mouse.lua has a mouse with buttons
        return false
    end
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

    --- The list's frame of the row whose text is `expr` (the n-th such); "top": the outermost group; "picked": the picked row.
    function P.row(expr, n)
        n = n or 1
        for i, row in ipairs(P.v.m:Rows()) do
            if row.expr == expr or expr == "top" and i == 1 or expr == "picked" and row.id == P.v.m.selected then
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

    -- the first line of a control's tooltip, as the pointer finds it
    local function titleOf(w)
        H.env.GameTooltip:Hide()
        w:Fire("OnEnter")
        local line = (W.tooltip().lines or {})[1]
        w:Fire("OnLeave")
        return line
    end

    --- The button with the word `key` on it, or in its tooltip for a tool, in the window or the dialog over it.
    function P.button(key, root)
        local word = P.words[key] or key
        local function is(w)
            if w.type == "HekiliKitButton" then
                return w.button.text:GetText() == word
            end
            return w.type == "HekiliKitIcon"
                and (
                    w.label == word
                    or P.plain(w.fs:GetText() or "") == word
                    or not w.label and w.atlas and titleOf(w) == word
                )
        end
        local function look(w)
            for _, c in ipairs(w and w.children or {}) do
                local b = c.frame:IsVisible() and (is(c) and c or look(c))
                if b then
                    return b
                end
            end
        end
        root = root or P.dlg.children[#P.dlg.children] or P.dlg
        return look(root.foot)
            or root == P.dlg and P.v.list and look(P.v.list.details[P.v.m.selected])
            or look(root.body)
    end
    local function click(b, key)
        assert(b, "no button " .. key)
        assert(not b.disabled, key .. " is off") -- the harness clicks a button that is off too
        press(b.button and b.button.frame or b.frame)
    end
    function P.press(key, root)
        click(P.button(key, root), key)
    end

    --- The "add_check" or "add_group" at the end of the group `expr`, pressed.
    function P.adder(expr, key)
        local _, row = P.row(expr)
        for _, b in ipairs(P.v.built["+" .. row.id].shown.cells["not"].children) do
            if b.label == P.words[key] then
                return b
            end
        end
    end
    function P.add(expr, key)
        click(P.adder(expr, key), key)
    end

    -- a line's text as it is drawn, not as the list was given it
    function P.drawn(f)
        return P.plain(f.cells[2]:GetText())
    end

    --- The issues on the screen: { text, marker, fix = its button, row = the frame a click goes to }, a dropped draft's too.
    function P.issues()
        local out = {}
        for _, f in ipairs(P.v.issues.list.frames) do
            if f:IsVisible() and f.row then
                out[f.index] =
                    { text = P.plain(f.row.cells.text.shown), marker = f.row.marker, fix = f.row.cells.fix, row = f }
            end
        end
        return out
    end

    --- What the block of the row `expr` shows, "yes", "no" or "unknown" ("result": the one under the Summary; a number: that
    --- line of the Summary), and what it says to the pointer, without colours.
    function P.block(expr)
        local block
        if type(expr) == "number" then
            block = P.v.summary.lines[expr].block
        else
            block = expr == "result" and P.v.summary.result or P.v.built[select(2, P.row(expr)).id].block
        end
        assert(block.w.frame:IsVisible(), "no block")
        H.env.GameTooltip:Hide()
        block.w:Fire("OnEnter")
        local said = table.concat(W.tooltip().lines or {}, "\n")
        block.w:Fire("OnLeave")
        return block.state, P.plain(said)
    end

    --- The number the row `expr` shows in the place of its block, or the one of the "result".
    function P.number(expr, n)
        local block = expr == "result" and P.v.summary.result or P.v.built[select(2, P.row(expr, n)).id].block
        assert(not (block.w.frame:IsVisible()), "it shows a block")
        local fs = (expr == "result" and P.v.summary.total or block.number).fs
        assert(fs:IsVisible())
        return P.plain(fs:GetText()):match("%S+$")
    end

    function P.plain(s)
        return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"))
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

    --- The controls of the row `expr`, as P.row finds it.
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
        for _, l in ipairs(P.v.summary.lines) do
            out[#out + 1] = l.row.frame:IsShown() and l.said.fs:GetText() or nil
        end
        return P.plain(table.concat(out, "\n"))
    end
    P.press_ = press
    --- A click at a place on the screen: on whatever has the mouse there.
    function P.at(x, y)
        local f, tie = mouse.hit(W, x, y)
        assert(not tie, "nothing decides which of two gets the click")
        press(assert(f, "nothing there"))
    end

    --- What the layout rules, checked by `C`, find wrong in the window (or under `root`), and how many cut names there are. A name of the game does not break, so a deep
    -- row's narrow column may cut it: the pointer has it whole.
    function P.broken(C, root)
        local left, cut = {}, 0
        for _, line in ipairs(C.bad) do
            left[#left + 1] = line
        end
        L.walk(root or P.dlg.body, function(w)
            if not w.frame:IsVisible() then
                return
            elseif w.type == "HekiliKitText" and w.fs:IsTruncated() then
                left[#left + 1] = "cut: " .. w.fs:GetText()
            elseif w.type == "HekiliKitChoice" or w.type == "HekiliKitSelect" then
                local shown = w.dd.text:GetText() or ""
                left[#left + 1] = shown == "" and "a drop-down shows nothing" or nil
                if w:ValueWidth() > w.dd.frame:GetWidth() then -- the harness does not place the template's own text
                    cut = cut + 1
                    H.env.GameTooltip:Hide()
                    local truncated = W.methods.IsTruncated
                    W.set("IsTruncated", function(fs) -- a box is one line; the harness cuts words alone
                        return fs == w.faceFs or truncated(fs)
                    end)
                    w:HoverIn()
                    W.set("IsTruncated", truncated)
                    local tip = W.tooltip()
                    local said = P.plain(table.concat(tip.lines or {}, "\n"))
                    w:HoverOut()
                    local whole = tip.spell or tip.item or said:find(P.plain(shown), 1, true)
                    left[#left + 1] = not whole and "no hover for a cut " .. shown or nil
                end
            end
        end)
        return left, cut
    end
    return P
end

return M
