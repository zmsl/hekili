-- tests/Forever/ui_kit_code_spec.lua (APL editor design 2.5, P3, V83, V86, lane K2): the code box: any language's spans
-- through the colouring library with the caret kept, the plain text in and out, issue marks, the caret hint.
local contract = require("Forever.helpers.kit_contract")

-- a toy language: dotted names in parts, numbers, | and &
local PACK = {
    colors = { word = "link", num = "gold", op = "dim" },
    tokenize = function(text)
        local out = {}
        for from, s, to in text:gmatch("()([%w_|&]+)()") do
            local kind = s:find("^%d") and "num" or s:find("[|&]") and "op" or "word"
            if not s:find("%w[|&]") and not s:find("[|&]%w") then
                out[#out + 1] = { from = from, to = to - 1, kind = kind, key = kind == "word" and "k:" .. s or nil }
            end
        end
        return out
    end,
}
local TIPS = { ["k:up"] = { title = "Up", summary = "It is on you.", type = "Yes/No" } }

describe("the UI kit code box", function()
    local C, W, K, F, host, log, w, picked, alphas, enabled
    before_each(function()
        C = contract.new()
        W, K, F, log = C.W, C.K, C.H.ns.lib.Format, {}
        host = C.host(800, 600)
        alphas, enabled = {}, {}
        require("Forever.helpers.nonspace_wrap")(W)
        W.set("SetAlpha", function(f, a)
            alphas[f] = a
        end)
        W.set("SetEnabled", function(f, on)
            enabled[f] = on
        end)
        W.set("GetCursorPosition", function(f)
            return rawget(f, "__caret") or 0
        end)
        W.set("HighlightText", function(_, from, to)
            picked = { from, to }
        end)
        W.set("SetCursorPosition", function(f, at)
            rawset(f, "__caret", at)
            local fn = f:GetScript("OnCursorChanged")
            if fn then
                fn(f, 0, 0, 1, 14)
            end
        end)
    end)
    after_each(function()
        assert.are.same({}, C.H.errors)
    end)

    local function make(o, width)
        w = C.AceGUI:Create("HekiliKitCode")
        w.frame:SetParent(host)
        w.frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
        w.frame:Show()
        w:SetWidth(width or 500)
        w:SetOptions(o)
        return w
    end
    local function raw()
        return w.edit:GetText(true)
    end
    local function typed(s) -- a key press, and the pause after it
        w.edit:SetFocus()
        W.type(s)
    end

    it("tells when the player leaves the box, with its plain text", function()
        make({ text = "", pack = PACK })
        local left
        w:SetCallback("OnFocusLost", function(_, _, text)
            left = text
        end)
        typed("buff.up | 3")
        assert.is_nil(left)
        w.edit:ClearFocus()
        assert.are.equal("buff.up | 3", left)
    end)

    it("colours the pack's spans, and gives and takes the plain text", function()
        make({ text = "buff.up | 3", pack = PACK })
        assert.are.equal("|cff71d5ffbuff|r.|cff71d5ffup|r |cffa19d92|||r |cffffd1003|r", raw())
        assert.are.equal("buff.up | 3", w.value)
        assert.are.same({ from = 6, to = 7, kind = "word", key = "k:up" }, w:GetSpans()[2])
        w:GetSpans()[1].from = 99 -- a copy
        assert.are.equal(1, w:GetSpans()[1].from)
        w:SetText("a|b") -- no pack's span: still one bar for the reader
        assert.are.equal("a||b", (raw():gsub("|cff%x%x%x%x%x%x", ""):gsub("|r", "")))
        assert.are.equal("a|b", w.value)
    end)

    it("keeps the caret and the text through a recolouring, wherever it stands", function()
        for _, text in ipairs({ "buff.up | 3", "|", "a||b", "up|", "3 & up\nup | 3" }) do
            make({ text = text, pack = PACK, lines = { 1, 9 } })
            local code = text:gsub("|", "||")
            for caret = 0, #text do
                local at = #text:sub(1, caret):gsub("|", "||")
                local colored, there = w.format(code, at)
                local back, c = F.StripColors(colored, there)
                assert.are.same({ code, at }, { back, c }, text .. " " .. caret)
            end
            C.AceGUI:Release(w)
        end
    end)

    it("tells its caller each change the player makes, and nothing of its caller's own", function()
        make({
            text = "up",
            pack = PACK,
            onChange = function(t)
                log[#log + 1] = t .. "/" .. w.value
            end,
        })
        w:SetText("up ")
        assert.are.same({}, log)
        typed("x")
        assert.are.same({ "up x/up x" }, log)
        F.Update(w.edit) -- the pause is over
        assert.are.same({ "up x/up x" }, log)
        assert.is_truthy(raw():find("|cff71d5ffx|r", 1, true))
    end)

    -- the client tells of a letter after its key; a program's SetText in between takes the player's flag off that event
    describe("a letter whose event comes late", function()
        local function late(s, between, user)
            w.edit:SetFocus()
            rawset(w.edit, "__text", raw() .. s)
            between()
            w.edit:GetScript("OnTextChanged")(w.edit, user or false)
        end
        local function told(t)
            log[#log + 1] = t
        end

        for what, between in pairs({
            ["the library's colours"] = function()
                F.Update(w.edit)
            end,
            ["the caller's issues"] = function()
                w:SetIssues({ { from = 1, to = 2, severity = "error" } })
            end,
        }) do
            it("is taken, told and coloured: " .. what .. " came first", function()
                make({ text = "ups", pack = PACK, onChange = told })
                late("x", between)
                assert.are.same({ "upsx", { "upsx" } }, { w.value, log })
                F.Update(w.edit)
                assert.are.equal("|cff71d5ffupsx|r", raw())
                assert.is_nil(w.issues)
                w.edit:GetScript("OnTextChanged")(w.edit, false) -- the colours' own
                assert.are.same({ "upsx" }, log)
            end)
        end

        it("is nobody's once the box is given back, or its caller has set another text", function()
            make({ text = "ups", pack = PACK, onChange = told })
            late("x", function()
                w:SetText("caller|")
            end)
            assert.are.same({ "caller|", {} }, { w.value, log })
            late("x", function()
                C.AceGUI:Release(w)
            end)
            assert.is_nil(w.value)
            assert.are.same({}, log)
            assert.are.equal("", raw()) -- nothing of it waits for the next user
        end)

        -- the library writes nothing where there is no colour to take off: the event keeps the player's flag
        it("is coloured in an emptied box too, where the colours came first", function()
            make({ text = "", pack = PACK, onChange = told })
            late("x", function()
                F.Update(w.edit)
            end, true)
            assert.are.same({ "x", { "x" }, "|cff71d5ffx|r" }, { w.value, log, raw() })
        end)

        it("shows in a box that turned read only before it", function()
            make({ text = "ups", pack = PACK })
            late("x", function()
                w:SetReadOnly(true)
            end, true)
            assert.are.equal("|Hkitspan:1|hupsx|h", (w.fs:GetText():gsub("|cff%x%x%x%x%x%x", ""):gsub("|r", "")))
        end)

        it("is in what Enter and Tab hand out in the same frame, and told once", function()
            for key, event in pairs({ ENTER = "OnEnterPressed", TAB = "OnTabPressed" }) do
                log = {}
                make({ text = "ups", pack = PACK, onChange = told })
                w:SetCallback(event, function(_, _, t)
                    log[#log + 1] = key .. " " .. t .. " " .. w.value
                end)
                late("x", function()
                    W.key(key)
                end, true)
                assert.are.same({ "upsx", key .. " upsx upsx" }, log)
            end
        end)
    end)

    it("a text the client changes as it takes it is the caller's still, until the player types", function()
        local real = W.methods.SetText
        W.set("SetText", function(f, s) -- modelled: a box of one line drops the line breaks
            real(f, f == (w and w.edit) and s:gsub("\n", "") or s)
        end)
        make({})
        w:SetOptions({
            pack = PACK,
            text = "a\nb",
            onChange = function(t)
                log[#log + 1] = t
            end,
        })
        w:SetIssues({ { from = 1, to = 1, severity = "error" } })
        w.edit:GetScript("OnTextChanged")(w.edit, false) -- the client's word of that SetText
        assert.are.same({ "a\nb", {} }, { w.value, log })
        assert.is_table(w.issues)
        typed("x")
        assert.are.same({ "abx", { "abx" } }, { w.value, log })
        assert.are.equal("|cff71d5ffabx|r", raw())
    end)

    it("Escape leaves the box and keeps the text (the slider's box restores: L2466)", function()
        make({ text = "up", pack = PACK })
        typed("s")
        assert.is_falsy(W.key("ESCAPE").game)
        assert.is_nil(W.focus())
        assert.are.equal("ups", w.value)
    end)

    it("one line: Enter and Tab are its caller's; many lines: Enter is the text's", function()
        make({ text = "up" })
        w:SetCallback("OnEnterPressed", function(_, _, t)
            log[#log + 1] = "enter " .. t
        end)
        w:SetCallback("OnTabPressed", function()
            log[#log + 1] = "tab"
        end)
        w.edit:SetFocus()
        W.key("ENTER")
        W.key("TAB")
        assert.are.same({ "enter up", "tab" }, log)
        assert.is_falsy(w.edit:IsMultiLine())
        w:SetLines({ 2, 4 })
        assert.is_nil(w.edit:GetScript("OnEnterPressed"))
    end)

    it("is as high as its text, between its lines", function()
        make({ text = "a", lines = { 2, 4 } })
        local line = K.TextHeight("A", "ChatFontNormal", 100)
        local h2 = w.box:GetHeight()
        local whole = w.frame:GetHeight()
        w:SetText("a\nb\nc")
        assert.are.equal(h2 + line, w.box:GetHeight())
        assert.are.equal(whole + line, w.frame:GetHeight()) -- the row under it moves down
        w:SetText(("a\n"):rep(20))
        assert.are.equal(h2 + 2 * line, w.box:GetHeight())
        assert.is_true(w.issueFs:GetTop() <= w.box:GetBottom()) -- the slot stays under the box
        make({ text = "a" })
        assert.are.equal(K.Theme.size.control, w.box:GetHeight())
        assert.are.equal(K.Theme.size.control + K.Theme.size.issue, w.frame:GetHeight()) -- a form row like any other
    end)

    it("measures a line once: a key costs its own line, whatever the text's length", function()
        local n, real, fonts = 0, C.W.methods.GetStringHeight, { "a", 12 }
        W.set("GetStringHeight", function(fs)
            n = n + 1
            return real(fs)
        end)
        W.set("GetFont", function()
            return unpack(fonts)
        end)
        local function measured(fn)
            n = 0
            fn()
            return n
        end
        local t = {}
        for i = 1, 40 do
            t[i] = "line " .. i
        end
        make({ text = table.concat(t, "\n"), pack = PACK, lines = { 2, 4 } })
        for _ = 1, 3 do
            assert.is_true(measured(function()
                typed("x")
            end) <= 3)
        end
        assert.are.equal(
            0,
            measured(function()
                w:SetIssues({
                    { from = 200, to = 201, severity = "error" },
                    { from = 300, to = 301, severity = "error" },
                })
            end)
        )
        for what, change in pairs({
            width = function()
                w:SetWidth(460)
            end,
            font = function()
                fonts = { "b", 12 }
                K.RequestLayout(w)
            end,
            size = function()
                fonts[2] = 14
                K.RequestLayout(w)
            end,
            pixels = function()
                w.frame.GetEffectiveScale = function()
                    return 0.8
                end
                K.RequestLayout(w)
            end,
        }) do
            assert.is_true(measured(change) >= 40, what)
        end
        local most = 0
        for i = 1, 400 do -- a player types on and on: only what stands in the text is worth keeping
            w:SetText("a" .. i .. "\nb" .. i)
            local kept = 0
            for _ in pairs(w.known) do
                kept = kept + 1
            end
            most = math.max(most, kept)
        end
        assert.is_true(most < 200, most)
        C.AceGUI:Release(w)
        assert.is_nil(next(w.known))
    end)

    it("marks the issues in the text and beside their lines, and moves nothing", function()
        make({ text = "up | 3\nbuff.up", pack = PACK, lines = { 2, 4 } })
        local h = w.frame:GetHeight()
        w:SetIssues({ { from = 11, to = 13, severity = "error" }, { from = 6, to = 6, severity = "warning" } })
        assert.are.equal(h, w.frame:GetHeight())
        local bad, warn = K.ColorCode("bad"), K.ColorCode("advanced")
        assert.are.equal(
            "|cff71d5ffup|r |cffa19d92|||r " .. warn .. "3|r\n|cff71d5ffbuf|r" .. bad .. "f.u|r|cff71d5ffp|r",
            raw()
        )
        local function marks()
            local out = {}
            for _, m in ipairs(w.marks) do
                if m:IsShown() then
                    out[#out + 1] = math.floor(w.sheet:GetTop() - m:GetTop() + 0.5)
                end
            end
            table.sort(out)
            return out
        end
        assert.are.same({ 0, K.TextHeight("A", "ChatFontNormal", 100) }, marks())
        assert.are.equal("up | 3\nbuff.up", w.value)
        typed("x") -- the places are the old text's: gone until the caller has judged the new one
        assert.are.same({}, marks())
        local before = raw()
        w:SetIssues({ { from = 1, to = 2, severity = "error" } })
        assert.are.equal(1, #marks())
        assert.are.equal(before, raw()) -- the box is not rewritten between two keys
        F.Update(w.edit) -- the pause after them
        assert.are.equal(1, raw():find(bad, 1, true))
        w:SetIssues(nil)
        assert.is_nil(raw():find(bad, 1, true))
        w:SetIssues({ { from = 40, to = 41, severity = "error" } }) -- past the end: the last line
        assert.are.equal(1, #marks())
        w:SetIssues(nil)
        assert.are.same({}, marks())
        assert.is_nil(raw():find(bad, 1, true))
    end)

    it("a new text drops the old one's issues, a new pack its colours; an error shows over a warning", function()
        make({ text = "up | 3", pack = PACK, lines = { 2, 4 } })
        local bad, warn = K.ColorCode("bad"), K.ColorCode("advanced")
        local error_, warning = { from = 1, to = 2, severity = "error" }, { from = 1, to = 6, severity = "warning" }
        for _, list in ipairs({ { error_, warning }, { warning, error_ } }) do
            w:SetIssues(list)
            assert.are.equal(bad .. "up|r" .. warn .. " || 3|r", raw())
            for i, issue in ipairs(list) do
                assert.are.equal(issue == warning, W.PF.Desaturated(w.marks[i]))
            end
        end
        w:SetText("up 3")
        assert.are.equal("|cff71d5ffup|r |cffffd1003|r", raw())
        assert.is_false(w.marks[1]:IsShown())
        w:SetPack({
            colors = { all = "good" },
            tokenize = function(text)
                return { { from = 1, to = #text, kind = "all" } }
            end,
        })
        assert.are.equal(K.ColorCode("good") .. "up 3|r", raw())
        assert.are.equal("all", w:GetSpans()[1].kind)
    end)

    it(
        "wraps beside its scroll bar, as high as the text is drawn; the caret stays in view, the wheel is the page's",
        function()
            local wheel = {}
            W.set("EnableMouseWheel", function(f, on)
                wheel[f] = on
            end)
            make({ text = "a", lines = { 1, 3 } }, 200)
            assert.is_false(wheel[w.scroll])
            w:SetText(("a|b "):rep(40)) -- its bars take the room of what is drawn
            assert.is_true(w.edit:GetRight() <= w.scroll:GetRight())
            assert.is_true(w.scroll:GetRight() + 20 <= w.box:GetRight())
            local line = K.TextHeight("A", "ChatFontNormal", 100)
            local high = K.TextHeight(("a||b "):rep(40), "ChatFontNormal", w.edit:GetWidth())
            assert.are.equal(line, K.TextHeight(("a"):rep(60), "ChatFontNormal", 100)) -- a word too long is cut at its line's end
            assert.is_true(K.TextHeight(("a"):rep(60), "ChatFontNormal", 100, true) > line) -- but for who asks
            assert.are.equal(line, K.TextHeight(("a"):rep(60), "ChatFontNormal", 100)) -- and not for the next one
            assert.is_true(high > 3 * line)
            assert.are.equal(high, w.edit:GetHeight())
            assert.is_true(wheel[w.scroll])
            local function caret(y)
                w.edit:GetScript("OnCursorChanged")(w.edit, 0, -y, 1, line)
                return w.scroll:GetVerticalScroll()
            end
            local view = w.scroll:GetHeight()
            assert.are.equal(6 * line - view, caret(5 * line)) -- under the view: its line is the last
            assert.are.equal(6 * line - view, caret(4 * line)) -- in it: nothing moves
            assert.are.equal(line, caret(line)) -- above it: the first
        end
    )

    it(
        "a text to read that goes on below its box ends in a fade, one word of it too, until its end is in view",
        function()
            local long = ("active_enemies>1&"):rep(20) .. "up" -- a condition has no spaces
            make({ text = long, pack = PACK, lines = { 2, 2 }, readOnly = true }, 300)
            local view = w.scroll:GetHeight()
            assert.is_true(w.sheet:GetHeight() > 2 * view)
            assert.is_true(w.fade:IsShown())
            w.scroll:SetVerticalScroll(w.sheet:GetHeight() - view)
            w.scroll:GetScript("OnVerticalScroll")(w.scroll, w.sheet:GetHeight() - view)
            assert.is_false(w.fade:IsShown())
            w:SetText(long)
            assert.is_true(w.fade:IsShown())
            w:SetText("up")
            assert.is_false(w.fade:IsShown())
            w:SetText(long)
            w:SetReadOnly(false) -- a box to type in has the caret and its bar
            assert.is_false(w.fade:IsShown())
            w:SetReadOnly(true)
            C.AceGUI:Release(w)
            local again = C.AceGUI:Create("HekiliKitCode")
            again:SetReadOnly(true)
            assert.are.same({ w, false }, { again, again.fade:IsShown() })
            w = again
        end
    )

    it("says under the box what the caret stands on, its line kept when it says nothing", function()
        local entry = TIPS["k:up"]
        make({
            text = "buff.up",
            pack = PACK,
            hint = true,
            tip = function(key)
                return key == "k:up" and entry or nil
            end,
        })
        local h = w.frame:GetHeight()
        assert.are.equal(K.Theme.size.control + 2 * K.Theme.size.issue, h)
        assert.are.equal("", w.hintFs:GetText())
        w.edit:SetCursorPosition(7)
        assert.are.equal(#raw(), rawget(w.edit, "__caret")) -- behind the coloured text, not 7 bytes into its codes
        w.edit:HighlightText(5, 7)
        assert.are.same({ #raw() - 14, #raw() }, picked) -- "up": before the code that starts it to behind the one that ends it
        assert.are.equal(K.InfoHint(TIPS["k:up"]), w.hintFs:GetText())
        w.edit:SetCursorPosition(5) -- before a word's first letter it stands on it too
        assert.are.equal(K.InfoHint(TIPS["k:up"]), w.hintFs:GetText())
        entry = { title = "Loaded" } -- a name came late
        w:OnTokenData()
        assert.are.equal(K.InfoHint(entry), w.hintFs:GetText())
        w.edit:SetCursorPosition(0) -- "buff" has no entry
        assert.are.equal("", w.hintFs:GetText())
        assert.are.equal(h, w.frame:GetHeight())
    end)

    it("read only: no box to type in, its names answer the pointer", function()
        make({
            text = "buff.up | 3",
            pack = PACK,
            readOnly = true,
            tip = function(key)
                return TIPS[key]
            end,
            onOpen = function(key)
                log[#log + 1] = key
            end,
        })
        assert.is_false(w.edit:IsShown())
        assert.are.equal(
            "|cff71d5ff|Hkitspan:1|hbuff|h|r.|cff71d5ff|Hkitspan:2|hup|h|r |cffa19d92|||r |cffffd1003|r",
            w.fs:GetText()
        )
        W.hyperlink("Enter", w.fs, 2)
        assert.are.equal("Up", W.tooltip().lines[1])
        W.hyperlink("Click", w.fs, 2)
        assert.are.same({ "k:up" }, log)
        w:SetIssues({ { from = 6, to = 7, severity = "error" } })
        W.hyperlink("Click", w.fs, 2) -- a marked name is still a zone
        assert.are.same({ "k:up", "k:up" }, log)
        w:SetReadOnly(false)
        assert.is_true(w.edit:IsShown())
        assert.is_false(w.fs:IsShown())
    end)

    -- how the box itself is drawn: its alpha, its fill's, and its edge's colour token
    local function look()
        local edge
        for token, c in pairs(K.Theme.color) do
            local e = W.PF.LastCall(w.edges[1], "SetColorTexture")
            edge = e[1] == c[1] and e[2] == c[2] and e[3] == c[3] and token or edge
        end
        return { alphas[w.box] or 1, alphas[w.fill] or 1, edge }
    end
    local TYPING = { 1, 1, "line" }

    it("off: dimmed as a whole, whatever its colours; no typing, and no names, read only or not", function()
        local off = K.Theme.look.off.alpha
        assert.is_true(off < 1)
        make({
            text = "buff.up",
            pack = PACK,
            readOnly = true,
            tip = function(key)
                return TIPS[key]
            end,
        })
        W.hyperlink("Enter", w.fs, 2)
        w:SetDisabled(true, "Not now.")
        assert.is_falsy(W.tooltip().shown) -- the name's own went with it
        assert.are.equal(off, look()[1])
        assert.is_nil(w.fs:GetText():find("|H", 1, true))
        for _, order in ipairs({ true, false }) do -- whichever is set last
            w:SetReadOnly(order)
            for _, f in ipairs({ w.edit, w.sheet, w.scroll, w.box }) do
                assert.is_falsy(f:IsMouseEnabled()) -- the row under them takes the pointer, and says why
            end
            w:Focus()
            assert.is_nil(W.focus())
        end
        assert.is_false(enabled[w.edit])
        w:SetDisabled(false)
        assert.are.same(TYPING, look())
        assert.is_true(enabled[w.edit] and w.edit:IsMouseEnabled())
        w:Focus()
        assert.are.equal(w.edit, W.focus())
        w:SetDisabled(true)
        assert.is_nil(W.focus())
    end)

    it("has another edge while it has the player's keys, as the Input", function()
        make({ text = "up" })
        w.edit:SetFocus()
        assert.are.same({ 1, 1, K.Theme.look.keyboard.edge }, look())
        w:SetWidth(400) -- laid out again: still
        assert.are.equal(K.Theme.look.keyboard.edge, look()[3])
        W.key("ESCAPE")
        assert.are.same(TYPING, look())
        w.edit:SetFocus()
        w:SetReadOnly(true)
        assert.are.equal(K.Theme.look.readOnly.edge, look()[3])
        w:SetReadOnly(false)
        assert.are.same(TYPING, look()) -- the client takes the keys from a hidden box
    end)

    it("read only: no fill and another edge, so it is no box to type in; names and help still answer", function()
        make({ text = "up", pack = PACK, label = "Text", help = "Help" })
        assert.are.same(TYPING, look())
        w:SetReadOnly(true)
        local want = K.Theme.look.readOnly
        assert.are.same({ 1, want.alpha, want.edge }, look())
        assert.is_true(want.alpha < 1 and want.edge ~= "line")
        assert.is_true(w.sheet:IsMouseEnabled())
        w.sheet:GetScript("OnEnter")(w.sheet)
        assert.are.same({ "Text", "Help" }, W.tooltip().lines)
        w.sheet:GetScript("OnLeave")(w.sheet)
        assert.is_falsy(W.tooltip().shown)
    end)

    describe("run through everything", function()
        local function use(b)
            b.frame:SetParent(host)
            b.frame:SetPoint("TOPLEFT")
            b.frame:Show()
            b:SetWidth(500)
            b:SetOptions({
                label = "Text",
                help = "Help",
                text = "up | 3",
                pack = PACK,
                lines = { 2, 5 },
                hint = true,
                tip = function(key)
                    return TIPS[key]
                end,
                onOpen = function() end,
                onChange = function() end,
                actions = { { text = "x" } },
            })
            b:SetIssues({ { from = 1, to = 2, severity = "error" } })
            b.edit:SetFocus()
            W.type("y")
            b.edit:SetCursorPosition(1)
            b:SetReadOnly(true)
        end

        it("comes back clean from the pool", function()
            local fresh, again, b = C.recycles("HekiliKitCode", use)
            assert.are.same(fresh, again)
            assert.is_nil(W.focus())
            C.AceGUI:Release(b)
            for _, k in ipairs({ "value", "pack", "tip", "onOpen", "spans", "issues" }) do
                assert.is_nil(b[k], k)
            end
        end)

        it("writes nowhere", function()
            C.sealed(function()
                use(C.AceGUI:Create("HekiliKitCode"))
            end, { host }, { pack = PACK, tips = TIPS })
        end)
    end)
end)
