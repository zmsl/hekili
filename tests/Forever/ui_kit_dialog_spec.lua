-- tests/Forever/ui_kit_dialog_spec.lua (APL editor plan, lane K0; design §2.5, V2-V4, V91): the kit's Dialog and Prompt.
-- Exactly one callback per open on every way out, results good until the callback returns, the overlay over the
-- parent window only, keys (Escape taken, the rest to the game). Each contract run is sealed (kit_contract). Not here:
-- the Escape order of nested dialogs and Escape in combat, which no probe has answered (L2436 b).
local contract = require("Forever.helpers.kit_contract")
local input = require("vendor.wowui-harness.input")

describe("the UI kit Dialog", function()
    local C, W, K, host, log
    before_each(function()
        C = contract.new()
        W, K = C.W, C.K
        host = C.host(800, 600, 40, 30)
        log = {}
    end)
    after_each(function()
        assert.are.same({}, C.H.errors)
    end)

    -- options for a dialog named `name` that logs its callback and what it reads of the dialog inside it
    local function spec(name, extra)
        local ref = {}
        local o = {
            title = "Title {spell:6603}",
            subtitle = "Under it",
            parent = host,
            build = function(body)
                local t = C.AceGUI:Create("HekiliKitText")
                t:SetText("Body")
                body:AddChild(t)
            end,
            buttons = {
                { key = "ok", text = "Accept", tip = "Keep it", accept = true },
                { key = "cancel", text = "Cancel" },
            },
            result = function()
                return { name = name, list = { 1, 2 } }
            end,
            onAccept = function(r)
                log[#log + 1] = ("%s accept %s %s %s"):format(name, r.name, ref.dlg.status, tostring(ref.dlg.how))
                assert.are.same(r, ref.dlg:GetResult())
                r.list[1] = "changed" -- the caller's copy: the dialog's own does not change
                assert.are.equal(1, ref.dlg:GetResult().list[1])
                assert.is_false(ref.dlg.frame:IsVisible())
            end,
            onCancel = function(how)
                log[#log + 1] = ("%s cancel %s"):format(name, how)
                if ref.dlg then
                    assert.are.same({ "cancelled", how }, { ref.dlg.status, ref.dlg.how })
                    assert.is_nil(ref.dlg:GetResult())
                end
            end,
        }
        for k, v in pairs(extra or {}) do
            o[k] = v
        end
        return o, ref
    end

    local function show(name, extra)
        local o, ref = spec(name, extra)
        ref.dlg = K.Dialog.Open(o)
        W.settle()
        return ref.dlg
    end

    local function button(dlg, key)
        for _, b in ipairs(dlg.buttons) do
            if b.key == key then
                return b.widget.button.frame
            end
        end
    end

    local function gone(dlg)
        assert.are.same({}, { dlg.status, dlg.how, dlg.readOnly, dlg.frame, dlg:GetResult() })
        dlg:Close("again") -- a closed one stays closed
        dlg:Press("ok")
        dlg:SetReadOnly(true, "x")
    end

    it("accepts once with a copy of the result, two clicks in one frame included, then lets everything go", function()
        C.sealed(function()
            local dlg = show("a")
            assert.are.same({ "open", false }, { dlg.status, dlg.readOnly })
            assert.are.same({ name = "a", list = { 1, 2 } }, dlg:GetResult())
            local b = button(dlg, "ok")
            input.Click(b)
            local onClick = b:GetScript("OnClick")
            if onClick then
                onClick(b)
            end
            gone(dlg)
        end)
        assert.are.same({ "a accept a accepted ok" }, log)
    end)

    it("cancels once on each other way out: Cancel, the corner button, Escape, Close, the window closing", function()
        local ways = {
            {
                "cancel",
                function(dlg)
                    input.Click(button(dlg, "cancel"))
                end,
            },
            {
                "close",
                function(dlg)
                    input.Click(dlg.shell.x)
                end,
            },
            {
                "escape",
                function()
                    W.key("ESCAPE")
                end,
            },
            {
                "mine",
                function(dlg)
                    dlg:Close("mine")
                end,
            },
            {
                "closed",
                function(dlg)
                    dlg:Close()
                end,
            },
            {
                "host_closed",
                function()
                    host:Hide()
                end,
            },
        }
        for _, way in ipairs(ways) do
            log = {}
            C.sealed(function()
                host:Show()
                local dlg = show("a")
                way[2](dlg)
                gone(dlg)
            end, { host })
            assert.are.same({ "a cancel " .. way[1] }, log)
            C = contract.new() -- each run on a new client: a pooled frame is another run's
            W, K, host = C.W, C.K, C.host(800, 600, 40, 30)
        end
    end)

    it("a window hidden with the whole interface keeps its dialog", function()
        local dlg = show("a")
        C.env.UIParent:Hide()
        C.env.UIParent:Show()
        assert.are.equal("open", dlg.status)
        assert.are.same({}, log)
    end)

    it("nested: the inner one tells its caller only; closing the outer closes the inner first", function()
        C.sealed(function()
            local outer = show("outer")
            local inner = show("inner", { parent = outer })
            input.Click(button(inner, "ok"))
            assert.are.equal("open", outer.status)
            show("inner", { parent = outer })
            outer:Close("mine")
            local again = show("outer")
            show("inner", { parent = again })
            host:Hide()
        end, { host })
        assert.are.same({
            "inner accept inner accepted ok",
            "inner cancel host_closed",
            "outer cancel mine",
            "inner cancel host_closed",
            "outer cancel host_closed",
        }, log)
    end)

    it("refuses a second open over the same window with busy, and one over a closed window or dialog", function()
        local first = show("first")
        assert.is_nil(show("second"))
        assert.are.equal("open", first.status)
        assert.is_not_nil(show("none", { parent = false, subtitle = false })) -- no window: its own place
        first:Close("done")
        assert.is_nil(show("late", { parent = first }))
        host:Hide()
        assert.is_nil(show("hidden"))
        assert.are.same(
            { "second cancel busy", "first cancel done", "late cancel host_closed", "hidden cancel host_closed" },
            log
        )
    end)

    it("closing and opening from inside a callback; a callback that raises still lets the dialog go", function()
        local dlg, second
        dlg = K.Dialog.Open({
            parent = host,
            buttons = { { key = "ok", text = "OK", accept = true } },
            onAccept = function()
                dlg:Close("inside")
                second = show("second")
                error("the caller's bug")
            end,
            onCancel = function(how)
                log[#log + 1] = how
            end,
        })
        dlg:Press("ok")
        assert.is_nil(dlg.status)
        assert.are.equal(1, #C.H.errors)
        assert.is_truthy(tostring(C.H.errors[1]):find("the caller's bug", 1, true))
        C.H.errors[1] = nil
        assert.are.equal("open", second.status)
        assert.is_true(second.frame:IsVisible())
        assert.are.same({}, log)
    end)

    describe("a build that ends its own open tells the caller once and leaves nothing out:", function()
        local function body(page)
            page:AddChild(C.AceGUI:Create("HekiliKitInput"))
        end
        local function bug()
            error("the caller's bug")
        end
        for what, way in pairs({
            ["it closes the dialog"] = {
                "a cancel mine",
                function()
                    show("a", {
                        build = function(page, dlg)
                            body(page)
                            dlg:Close("mine")
                        end,
                    })
                end,
            },
            ["it raises"] = {
                "a cancel error",
                function()
                    show("a", {
                        build = function(page)
                            body(page)
                            bug()
                        end,
                    })
                end,
                true,
            },
            ["a prompt's validate raises"] = {
                "prompt error",
                function()
                    K.Prompt.Open({
                        parent = host,
                        input = { value = "x", validate = bug },
                        choices = { { key = "ok", text = "OK" } },
                        onCancel = function(how)
                            log[#log + 1] = "prompt " .. how
                        end,
                    })
                end,
                true,
            },
        }) do
            it(what, function()
                local frames
                for i = 1, 5 do
                    log = {}
                    local ok, err = pcall(way[2])
                    assert.is_true(ok, tostring(err))
                    assert.are.same({ way[1] }, log)
                    assert.are.equal(way[3] and 1 or 0, #C.H.errors)
                    if way[3] then
                        assert.is_truthy(tostring(C.H.errors[1]):find("the caller's bug", 1, true))
                        C.H.errors[1] = nil
                    end
                    for typeName, n in pairs(K.live) do
                        assert.are.equal(0, n, typeName)
                    end
                    C.H.RunTimers(C.env.GetTime() + 1)
                    frames = i <= 2 and #W.host.frames or frames
                end
                assert.are.equal(frames, #W.host.frames)
                assert.are.equal("open", show("next").status) -- the window is free
            end)
        end
    end)

    it("covers its parent only (V91): overlay = the window, above its content, nested = the parent dialog", function()
        local child = C.env.CreateFrame("Button", nil, host)
        child:SetFrameLevel(50)
        child:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
        child:SetSize(20, 20)
        child:Show()
        local dlg = show("a")
        local function box(f)
            local r = W.rect(f)
            return { r.left, r.top, r.width, r.height }
        end
        assert.are.same({ 40, 30, 800, 600 }, box(dlg.overlay))
        assert.is_true(dlg.overlay:GetFrameLevel() > 50)
        assert.are.same({ dlg.overlay }, input.Under(W.host.frames, W.solved, 45, 35)) -- it takes the mouse there
        assert.are.same({}, input.Under(W.host.frames, W.solved, 20, 20)) -- beside the window: the game's
        assert.is_true(dlg.frame:GetFrameLevel() > dlg.overlay:GetFrameLevel())
        assert.are.equal(host, dlg.overlay:GetParent())
        assert.are.equal(host:GetFrameStrata(), dlg.overlay:GetFrameStrata())
        local inner = show("b", { parent = dlg })
        assert.are.same(box(dlg.frame), box(inner.overlay))
        inner:Close()
        dlg:Close()
        local free = show("c", { parent = false })
        assert.is_nil(free.overlay)
        -- nothing the kit made takes the mouse over the whole screen
        local screen = W.rect(C.env.UIParent)
        for _, f in ipairs(W.host.frames) do
            if f == free.shell.overlay or f == free.frame then
                local ok, r = pcall(W.rect, f)
                assert.is_true(not f:IsVisible() or (ok and r.width < screen.width and r.height < screen.height))
            end
        end
        assert.is_false(free.shell.overlay:IsVisible())
    end)

    it("keys (V91): all but Escape reach the game; a focused box takes its own, and the first Escape", function()
        local field
        local dlg = show("a", {
            build = function(body)
                field = C.AceGUI:Create("HekiliKitInput")
                body:AddChild(field)
            end,
        })
        for _, key in ipairs({ "W", "SPACE", "ENTER", "TAB", "1" }) do
            assert.is_true(W.key(key).game, key)
        end
        field:Focus()
        for _, key in ipairs({ "W", "TAB", "ENTER", "LEFT" }) do
            local r = W.key(key)
            assert.is_falsy(r.game, key)
            assert.are.same({ field.edit }, r.to, key)
        end
        W.key("ESCAPE") -- leaves the box
        assert.are.equal("open", dlg.status)
        assert.is_falsy(W.key("ESCAPE").game) -- closes the dialog, and the game's menu stays shut
        assert.are.same({ "a cancel escape" }, log)
        C.H.RunTimers(C.env.GetTime() + 1)
        dlg = show("b") -- the same frames again: the flag Escape turned off is back
        assert.is_true(W.key("W").game)
        for _, name in ipairs(C.env.UISpecialFrames) do
            assert.are_not.equal(dlg.frame, C.env[name])
        end
    end)

    describe("focus (V91): a text box behind a new dialog lets go of the keys", function()
        local BOX =
            { HekiliKitInput = "edit", HekiliKitCode = "edit", EditBox = "editbox", HekiliCustomEditor = "editBox" }
        for typeName, name in pairs(BOX) do
            it(typeName, function()
                -- what the multi-line editor reads and the headless client lacks: its template's bar, the caret
                C.env.CreateFrame("Slider", "HekiliCustomEditor1ScrollFrameScrollBar", C.env.UIParent)
                W.set("GetCursorPosition", function(f)
                    return #f:GetText()
                end)
                local w = C.AceGUI:Create(typeName)
                local box = w[name]
                w.frame:SetParent(host)
                w.frame:SetPoint("TOPLEFT", host, "TOPLEFT", 0, 0)
                w:SetWidth(200)
                w.frame:Show()
                box:SetFocus()
                W.type("x")
                local dlg = show("a")
                assert.is_nil(W.focus())
                assert.is_true(W.key("W").game)
                assert.are.equal("x", (box:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
                box:SetFocus() -- a click cannot reach it (the overlay), a program can: a refused open clears it too (R1)
                assert.is_nil(show("second"))
                assert.is_nil(W.focus())
                assert.is_falsy(W.key("ESCAPE").game)
                assert.is_nil(dlg.status)
                assert.are.same({ "second cancel busy", "a cancel escape" }, log)
            end)
        end
    end)

    -- (K0 R1) a box that commits as it loses the focus runs its caller's callback: Open looks at the window after it
    it("a commit on losing the focus that hides the window, or opens a dialog itself, refuses the open", function()
        local function boxed(commit)
            local done -- as the client: a box that has lost the focus already tells nobody again
            C.AceGUI:SetFocus({
                ClearFocus = function()
                    if not done then
                        done = true
                        commit()
                    end
                end,
            })
        end
        boxed(function()
            host:Hide()
        end)
        assert.is_nil(show("a"))
        host:Show()
        boxed(function()
            show("inner")
        end)
        assert.is_nil(show("b"))
        assert.are.same({ "a cancel host_closed", "b cancel busy" }, log)
    end)

    it("Escape closes an open drop-down or menu first, and only that; then the dialog", function()
        for _, typeName in ipairs({ "HekiliKitChoice", "HekiliPresetPicker" }) do
            local w
            local dlg = show("a", {
                build = function(body)
                    w = C.AceGUI:Create(typeName)
                    body:AddChild(w)
                    if w.dd then
                        w:SetList({ a = "A", b = "B" }, { "a", "b" })
                    else
                        w:SetMenu({ { key = "x", text = "Export" } })
                    end
                end,
            })
            local function isOpen()
                return w.dd and w.dd.open or not w.dd and w.pullout ~= nil or false
            end
            input.Click(w.dd and w.dd.button_cover or w.menu.frame)
            assert.is_true(isOpen(), typeName)
            assert.is_falsy(W.key("ESCAPE").game) -- the game's menu stays shut
            assert.is_false(isOpen(), typeName)
            assert.are.equal("open", dlg.status)
            C.H.RunTimers(C.env.GetTime() + 1)
            assert.is_true(W.key("W").game) -- and the player walks again
            assert.is_falsy(W.key("ESCAPE").game)
            assert.is_nil(dlg.status)
            C.H.RunTimers(C.env.GetTime() + 1)
        end
        assert.are.same({ "a cancel escape", "a cancel escape" }, log)
    end)

    it("combat that starts as Escape closes a drop-down leaves the player the keys", function()
        local w
        local dlg = show("a", {
            build = function(body)
                w = C.AceGUI:Create("HekiliKitChoice")
                body:AddChild(w)
                w:SetList({ a = "A" }, { "a" })
            end,
        })
        input.Click(w.dd.button_cover)
        W.key("ESCAPE")
        C.H.ctl.combat = true -- the function was taken when the file loaded
        C.H.RunTimers(C.env.GetTime() + 1)
        assert.is_true(W.key("W").game)
        assert.are.equal("open", dlg.status)
    end)

    it("a click on the dimmed area closes only a dialog that asks for it", function()
        local function outside(dlg)
            input.Fire(dlg.overlay, "OnMouseDown", "LeftButton")
        end
        local dlg = show("a")
        outside(dlg)
        assert.are.equal("open", dlg.status)
        dlg:Close()
        outside(show("b", { dismiss = true }))
        assert.are.same({ "a cancel closed", "b cancel outside" }, log)
    end)

    it("a filled dialog's body is one step under the title's line and one over the foot's (owner 12-23)", function()
        local room
        local dlg = show("a", {
            fill = true,
            onRoom = function(h)
                room = h
            end,
        })
        local lines, body = dlg.shell.lines, W.rect(dlg.body.frame).top
        local over, under = body - W.rect(lines[1]).top, W.rect(lines[2]).bottom - (body + room)
        assert.are.equal(K.Space("m"), over)
        assert.are.equal(over, under)
    end)

    it(
        "a drag's last size is always laid out, also when it comes right after another one and the button is let go",
        function()
            local room
            local dlg = show("a", {
                fill = true,
                onRoom = function(h)
                    room = h
                end,
            })
            local first = room
            local function later(seconds)
                C.H.ctl.now = C.H.ctl.now + seconds
                C.H.RunTimers(C.H.ctl.now)
                W.settle()
            end
            for n = 1, 3 do
                host:SetSize(800 + 10 * n, 600 + 10 * n)
                W.settle()
                later(0.03)
            end
            assert.are.equal(830, dlg.frame:GetWidth()) -- the frame at once
            assert.are.equal(810, dlg.width) -- what is in it: at the first step
            later(0.02) -- a tenth of a second after the first: laid out; then one last step at once
            assert.are.equal(830, dlg.width)
            host:SetSize(850, 650)
            W.settle()
            assert.are.equal(830, dlg.width)
            later(0.1)
            assert.are.same({ 850, 650, first + 50 }, { dlg.width, dlg.tall, room })
            assert.are.equal(850 - 2 * K.Space("l"), W.rect(dlg.body.frame).width)
            later(1)
            host:SetSize(800, 600) -- and one alone at once
            W.settle()
            assert.are.same({ 800, 600, first }, { dlg.width, dlg.tall, room })
        end
    )

    it("tells the room its body has when its height is fixed, and again when a notice takes some of it", function()
        local rooms = {}
        local dlg = show("a", {
            height = 400,
            onRoom = function(room)
                rooms[#rooms + 1] = room
            end,
        })
        local function free() -- from the body's top to a large gap over the buttons
            return W.rect(dlg.foot.frame).top - K.Space("l") - W.rect(dlg.body.frame).top
        end
        assert.are.equal(1, #rooms)
        assert.are.equal(free(), rooms[1])
        dlg:SetNotice("A line")
        W.settle()
        assert.is_true(rooms[#rooms] < rooms[1])
        assert.are.equal(free(), rooms[#rooms])
        -- two lines: one under the other at the same edge, and the body as far below them as below one
        local function gap()
            local rows = dlg.notice.children[1].children
            return W.rect(dlg.body.frame).top - W.rect(rows[#rows].frame).bottom, rows
        end
        local one = gap()
        dlg:SetNotice("A line\nAnother")
        W.settle()
        local two, rows = gap()
        assert.are.equal(one, two)
        assert.are.equal(W.rect(rows[1].frame).left, W.rect(rows[2].frame).left)
        assert.is_true(W.rect(rows[2].frame).top >= W.rect(rows[1].frame).bottom)
        dlg:SetNotice(nil)
        W.settle()
        assert.are.equal(rooms[1], rooms[#rooms])
    end)

    it("focus inside the dialog works; closing it leaves nothing focused", function()
        local field
        local dlg = show("a", {
            build = function(body)
                field = C.AceGUI:Create("HekiliKitInput")
                body:AddChild(field)
            end,
        })
        field:Focus()
        assert.are.equal(field, C.AceGUI.FocusedWidget)
        W.type("ab")
        assert.are.equal("ab", field.value)
        dlg:Close()
        assert.is_nil(W.focus())
        assert.is_nil(C.AceGUI.FocusedWidget)
        assert.is_true(W.key("W").game)
    end)

    it("read only: accepting is off with its notice, the caller's own state comes back after", function()
        local dlg = show("a", { notice = "Mine" })
        dlg:SetButton("cancel", { tip = "Bye" })
        dlg:SetReadOnly(true, "Read-only in combat.")
        assert.are.equal("Read-only in combat.", dlg.notice.raw)
        dlg:Press("ok")
        assert.are.equal("open", dlg.status)
        dlg:SetReadOnly(false)
        assert.are.equal("Mine", dlg.notice.raw)
        dlg:SetButton("ok", { disabled = true, tip = "Must be a number." })
        dlg:Press("ok")
        assert.are.equal("open", dlg.status)
        input.Fire(button(dlg, "ok"), "OnEnter")
        assert.are.same({ "Must be a number." }, W.tooltip().lines) -- the reason, on the button that is off
        dlg:SetButton("ok", { disabled = false })
        dlg:Press("ok")
        assert.are.same({ "a accept a accepted ok" }, log)
    end)

    it("read only: what its caller turns off or on meanwhile is so afterwards", function()
        local a, b
        local dlg = show("a", {
            build = function(body)
                a, b = C.AceGUI:Create("HekiliKitButton"), C.AceGUI:Create("HekiliKitButton")
                b:SetDisabled(true, "Not yet.")
                body:AddChild(a)
                body:AddChild(b)
            end,
        })
        dlg:SetReadOnly(true, "In combat.")
        a:SetDisabled(true, "The first.")
        b:SetDisabled(false)
        dlg:Lock()
        dlg:Lock()
        assert.are.same({ "In combat.", "In combat." }, { a.reason, b.reason })
        dlg:SetReadOnly(false)
        assert.are.same({ true, "The first.", false }, { a.disabled, a.reason, b.disabled })
    end)

    it(
        "read only: the body's controls are off with the reason, each has its own state back; a typed text counts",
        function()
            local on, off, box, left
            local told = 0
            local dlg = show("a", {
                onReadOnly = function()
                    told = told + 1
                end,
                build = function(body)
                    on, off = C.AceGUI:Create("HekiliKitButton"), C.AceGUI:Create("HekiliKitButton")
                    off:SetDisabled(true, "Not yet.")
                    box = C.AceGUI:Create("HekiliKitInput")
                    box:SetOptions({ label = "Value", value = "" })
                    box:SetCallback("OnFocusLost", function(_, _, text)
                        left = text
                    end)
                    local row = C.AceGUI:Create("HekiliKitRow") -- controls under a container too
                    body:AddChild(row)
                    row:AddChild(on)
                    row:AddChild(off)
                    body:AddChild(box)
                end,
            })
            box:Focus()
            W.type("7")
            for _ = 1, 2 do -- called again while it is read only: nothing of its own state is lost
                dlg:SetReadOnly(true, "In combat.")
                assert.are.equal("7", left)
                assert.is_nil(W.focus())
                for _, w in ipairs({ on, off, box }) do
                    assert.are.same({ true, "In combat." }, { w.disabled, w.reason })
                end
            end
            local late = C.AceGUI:Create("HekiliKitButton") -- built while it is read only
            dlg.body:AddChild(late)
            dlg:Lock()
            assert.are.same({ true, "In combat." }, { late.disabled, late.reason })
            assert.are.equal(2, told)
            dlg:SetReadOnly(false)
            assert.are.same({ false, 3 }, { late.disabled, told })
            assert.are.same(
                { false, true, "Not yet.", false },
                { on.disabled, off.disabled, off.reason, box.disabled or false }
            )
            dlg:Close()
            assert.is_false(C.AceGUI:Create("HekiliKitButton").disabled) -- the pool keeps none of it
        end
    )

    it("is as high as its content, or as high as told; it follows a body that grows", function()
        local t
        local dlg = show("a", {
            build = function(body)
                t = C.AceGUI:Create("HekiliKitText")
                t:SetText("One")
                body:AddChild(t)
            end,
        })
        local h = W.rect(dlg.frame).height
        t:SetText(("word "):rep(150)) -- wraps: the headless text model reads no line breaks
        local lines = t.fs:GetStringHeight() / 14
        assert.is_true(lines > 1)
        assert.are.equal(h + (lines - 1) * 14, W.rect(dlg.frame).height)
        local pad = K.Space("l")
        assert.are.equal(W.rect(dlg.frame).bottom - pad, W.rect(dlg.foot.frame).bottom)
        dlg:Close()
        dlg = show("a", { height = 400, width = 500 })
        assert.are.same({ 500, 400 }, { W.rect(dlg.frame).width, W.rect(dlg.frame).height })
    end)

    it("opened and closed 100 times: no new frame, no widget left out", function()
        local live, frames
        for i = 1, 100 do
            show("a"):Close()
            C.H.RunTimers(C.env.GetTime() + 1)
            if i == 2 then
                frames = #W.host.frames
                live = 0
                for _, n in pairs(K.live) do
                    live = live + n
                end
            end
        end
        assert.are.equal(frames, #W.host.frames)
        assert.are.equal(0, live)
    end)

    it(
        "the gallery opens a dialog over its window, one over that and a prompt; closing the window ends them",
        function()
            C.H.Hekili.IsDev = true
            K.OpenGallery()
            local function press(w, name)
                if w.type == "HekiliKitButton" and w.raw == name then
                    w:Fire("OnClick")
                    return true
                end
                for _, c in ipairs(w.children or {}) do
                    if press(c, name) then
                        return true
                    end
                end
            end
            local before = K.live.HekiliKitInput
            assert.is_true(press(K.GalleryPage(), "Open a dialog"))
            assert.are.equal(before + 1, K.live.HekiliKitInput)
            press(K.GalleryPage(), "Open a prompt") -- busy: the window has its dialog
            assert.are.equal(before + 1, K.live.HekiliKitInput)
            K.GalleryClose()
            assert.are.equal(0, K.live.HekiliKitInput)
        end
    )

    describe("Prompt", function()
        local function prompt(extra)
            local o = {
                title = "New List",
                text = "Name it.",
                parent = host,
                input = {
                    value = "",
                    validate = function(s)
                        return s ~= "", s == "" and "Empty." or nil
                    end,
                },
                choices = { { key = "ok", text = "OK" }, { key = "cancel", text = "Cancel", accept = false } },
                onAccept = function(r)
                    log[#log + 1] = r.choice .. "=" .. tostring(r.text)
                end,
                onCancel = function(how)
                    log[#log + 1] = how
                end,
            }
            for k, v in pairs(extra or {}) do
                o[k] = v
            end
            return K.Prompt.Open(o)
        end

        it("hands back the choice and the text; Enter accepts, but not a text that is not valid", function()
            C.sealed(function()
                local dlg = prompt()
                local field = dlg.body.children[2]
                field:Focus()
                W.key("ENTER")
                assert.are.same({ "open", "" }, { dlg.status, dlg.text })
                W.type("aoe")
                assert.are.equal("aoe", dlg.text)
                W.key("ENTER")
                assert.are.same({}, { dlg.status, dlg.choice, dlg.text })
            end)
            assert.are.same({ "ok=aoe" }, log)
        end)

        it("with no box: each choice accepts with its key, one marked so cancels", function()
            local three = {
                { key = "keep", text = "Keep" },
                { key = "drop", text = "Drop" },
                { key = "no", text = "No", accept = false },
            }
            for _, key in ipairs({ "keep", "drop", "no" }) do
                prompt({ input = false, choices = three }):Press(key)
            end
            assert.are.same({ "keep=nil", "drop=nil", "no" }, log)
        end)

        it("with a drop-down: what it shows when a choice is pressed is handed back", function()
            local function ask(value, take)
                local dlg = prompt({
                    input = false,
                    pick = { label = "Instead", items = { "b", "a" }, value = value },
                    onAccept = function(r)
                        log[#log + 1] = r.choice .. "=" .. tostring(r.pick)
                    end,
                })
                if take then
                    dlg.body.children[2].children[2]:SetValue(take)
                end
                dlg:Press("ok")
            end
            ask()
            ask("a")
            ask(nil, "a")
            assert.are.same({ "ok=b", "ok=a", "ok=a" }, log)
        end)
    end)
end)
