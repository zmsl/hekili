local _, ns = ...
-- UI/Kit/Dialog.lua (APL editor plan, lane K0): the kit's modal base and the small Prompt on it. A dialog covers the
-- window it was opened over and nothing else (owner 2026-12-21): its overlay is a child of that window, the window's
-- own rectangle, above its content; no parent, no overlay. A filled one over the options window covers its inside only: the border,
-- the title plate and the corner the player sees are that window's own and go on working (owner 2026-12-24). The rest of the screen stays live. Keys: the dialog's own
-- OnKeyDown takes Escape and lets every other key through to the game (live 2026-12-21; never UISpecialFrames, which
-- closes every listed window); a focused text box takes its keys itself, so Escape first leaves the box; an open
-- drop-down or menu takes none, so the dialog closes that before itself.
-- The exactly-once rule lives here only: every way out goes through one guarded exit, which fires onAccept(result) or
-- onCancel(how) once per open. The dialog hands its result back and writes it nowhere.
-- `page`: the scroll frame that gets the wheel over the dialog's other parts; its caller may set it.
-- Read back: `status` ("open", "accepted", "cancelled"), `how`, `readOnly`, GetResult(); good until the callback
-- returns, then the frames go back to the pool and they are nil.

local K = ns.UIKit
local AceGUI = LibStub("AceGUI-3.0")
local CreateFrame = ns.Facade.CreateFrame
local UIParent = UIParent
local InCombatLockdown = ns.Facade.InCombatLockdown
local C_Timer = C_Timer

local type, pairs, ipairs, max, min, pcall, setmetatable = type, pairs, ipairs, math.max, math.min, pcall, setmetatable
local tremove, select = table.remove, select
local geterrorhandler = geterrorhandler

local WIDTH = 420 -- a dialog that names no width
local CLOSE = 24 -- the close button's square
local REST = 0.1 -- between two layouts of a dialog whose window is dragged larger: its frame follows at once
local EDGE = 4 -- the backdrop's own edge: a filled dialog's lines stay inside it
local DIM = 0.6 -- how much a dialog that is not filled darkens what it covers
local REACH = 200 -- further over its window no part of it stands: with four dialogs over each other about 25 each
local HIGH = 9100 -- a window up to here has room for four dialogs, each at its REACH
local WINDOW = K.Theme.window
local GRIPS = { "sizer_e", "sizer_s", "sizer_se" } -- the parts of the options window the player sizes it by

local Dialog = { isKitDialog = true }
local meta = { __index = Dialog }
K.Dialog = {}

local shells = {} -- closed dialogs' frames, to use again
local open = {} -- the open dialogs with no parent dialog: one per window (key: the window, or UIParent)

local function copy(v)
    if type(v) ~= "table" then
        return v
    end
    local t = {}
    for k, x in pairs(v) do
        t[k] = copy(x)
    end
    return t
end

-- The frames ---------------------------------------------------------------------------------------------------------

-- the highest frame level inside `f`, hidden frames too: they may be shown under the dialog
local function topLevel(f)
    local level = f:GetFrameLevel() or 0
    for i = 1, f:GetNumChildren() do
        level = max(level, topLevel((select(i, f:GetChildren()))))
    end
    return level
end

-- The level for the overlay over `window`: above all in it. The client has none over 10000, and at that one nothing lies over
-- anything: one odd frame far up does not count, and a window that stands too near it (`base`: at the bottom) goes down a little first.
local function levelOver(window, base)
    if base and window:GetFrameLevel() > HIGH then
        window:SetFrameLevel(HIGH)
    end
    return min(topLevel(window), window:GetFrameLevel() + REACH) + 1
end

-- Only out of combat may the propagation be changed. `passes` is what the frame does now.
local function propagate(shell, on)
    if shell.passes ~= on and not InCombatLockdown() then
        shell.frame:SetPropagateKeyboardInput(on)
        shell.passes = on
    end
end

-- Escape stops at the dialog for that key only; the flag is read after the handler, so it goes back a moment later
local function passLater(shell, done)
    C_Timer.After(0, function()
        propagate(shell, true)
        done()
    end)
end

local function newShell()
    local shell = {}
    local overlay = CreateFrame("Frame", nil, UIParent)
    overlay:Hide()
    overlay:EnableMouse(true) -- the window under it takes no click and no wheel while the dialog is up
    overlay:EnableMouseWheel(true)
    overlay:SetScript("OnMouseWheel", function(_, delta) -- over what does not scroll itself: the window's page, where its view names one
        local page = shell.dlg and shell.dlg.page
        if page and page:IsVisible() then
            page:GetScript("OnMouseWheel")(page, delta)
        end
    end)
    overlay:SetScript("OnMouseDown", function()
        if shell.dlg and shell.dlg.o.dismiss then
            shell.dlg:Close("outside")
        end
    end)
    local dim = overlay:CreateTexture(nil, "BACKGROUND")
    dim:SetAllPoints(overlay)
    dim:SetColorTexture(0, 0, 0, DIM)
    local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    f:Hide()
    f:EnableMouse(true)
    local x = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    x:SetSize(CLOSE, CLOSE)
    x:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
    x:SetScript("OnClick", function()
        shell.dlg:Close("close")
    end)
    f:SetScript("OnKeyDown", function(_, key)
        local dlg = shell.dlg
        -- a nested dialog's Escape is its own; in combat the flag cannot be set, so Escape goes to the game untouched
        if key == "ESCAPE" and dlg and #dlg.children == 0 and not InCombatLockdown() then
            propagate(shell, false)
            local list = AceGUI.FocusedWidget
            if not (list and list.open) then
                return dlg:Close("escape")
            end
            AceGUI:ClearFocus()
            passLater(shell, function()
                if not shell.passes then -- combat came first: no keys rather than all of them
                    f:EnableKeyboard(false)
                end
            end)
        else
            propagate(shell, true)
        end
    end)
    local function hidden() -- the window this dialog is over went away (its own Hide has closed the status by then)
        local dlg = shell.dlg
        local p = dlg and dlg.status == "open" and not dlg.leaving and dlg.window
        while p and p ~= UIParent do -- the whole interface hidden (Alt+Z) is no close: it comes back
            if not p:IsShown() then
                dlg:Close("host_closed")
                return
            end
            p = p:GetParent()
        end
    end
    overlay:SetScript("OnHide", hidden)
    overlay:SetScript("OnSizeChanged", function()
        if shell.dlg and shell.dlg.built and shell.dlg.o.fill then
            shell.dlg:FillWindow()
        end
    end)
    shell.overlay, shell.frame, shell.x = overlay, f, x
    return shell
end

local function part(shell, typeName, style)
    local w = AceGUI:Create(typeName)
    w:SetStyle(style)
    w.frame:SetParent(shell.frame)
    w.frame:Show()
    return w
end

local function put(w, frame, left, y)
    w.frame:ClearAllPoints()
    w.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -y)
end

-- the size of what a filled dialog covers; one over another filled one covers that
local function sizeOver(self)
    local w, h = self.window:GetSize()
    if self.inside and self.window == self.host.frame then
        w, h = w - 2 * WINDOW.border, h - WINDOW.title - WINDOW.foot
    end
    return max(1, w), max(1, h)
end

-- the dialog's box: its own border, or none inside the options window, which has one
local function drawBox(self)
    local f, bd, c = self.frame, K.Theme.backdrop.panel, K.Color("bg")
    f:SetBackdrop(self.inside and { bgFile = bd.backdrop.bgFile } or bd.backdrop)
    f:SetBackdropColor(c[1], c[2], c[3], 1)
    f:SetBackdropBorderColor(bd.border[1], bd.border[2], bd.border[3], bd.border[4])
end

-- a filled dialog has a line under the head and one over the foot, each a step away from the body
local function drawLines(self, head, foot)
    local lines, on = self.shell.lines, self.o.fill
    if on and not lines then
        lines = {}
        for i = 1, 2 do
            local c = K.Color("line")
            lines[i] = self.frame:CreateTexture(nil, "BORDER")
            lines[i]:SetColorTexture(c[1], c[2], c[3], 1)
        end
        self.shell.lines = lines
    end
    for i, t in ipairs(lines or {}) do
        t:SetShown(on and true or false)
        if on then
            local side, edge = i == 1 and "TOPLEFT" or "BOTTOMLEFT", self.inside and 0 or EDGE
            t:ClearAllPoints()
            t:SetPoint(side, self.frame, side, edge, i == 1 and -head or foot)
            t:SetSize(max(1, self.width - 2 * edge), K.px or 1)
        end
    end
end

-- from the head to the body: a filled dialog has a line between them, a step under it as there is one over the foot's
function Dialog:Under()
    return K.Space("m") + (self.o.fill and K.Space("s") or 0)
end

-- from the dialog's side to its parts, from its lower edge to the buttons, from the body to the buttons, and from its upper edge to the head
local function pads(self)
    local l, m = K.Space("l"), K.Space("m")
    if self.inside then -- where the options window's own content and Close stand
        return WINDOW.content - WINDOW.border, WINDOW.content - WINDOW.foot, 2 * m, WINDOW.head - WINDOW.title
    end
    return l, self.o.fill and m or l, self.o.fill and 2 * m or l, l
end

--- How wide the head and the body are.
function Dialog:Inner()
    return max(1, self.width - 2 * pads(self))
end

local function setWidths(self)
    local pad = pads(self)
    self.head:SetWidth(self:Inner())
    self.body:SetWidth(self:Inner())
    self.foot:SetWidth(max(1, self.width - pad - (self.inside and WINDOW.button - WINDOW.border or pad)))
end

--- Head, body and foot from the top; the dialog is as high as they are when the caller gave no height.
function Dialog:Place()
    if not self.built then
        return
    end
    local pad, low, over, top = pads(self)
    local f, high = self.frame, self.high
    local head, foot = top + (high[self.head] or 0), high[self.foot] or 0
    put(self.head, f, pad, top)
    local y = head + self:Under()
    put(self.body, f, pad, y)
    local h = self.tall or y + (high[self.body] or 0) + over + foot + low
    f:SetSize(self.width, h)
    put(self.foot, f, pad, h - low - foot)
    drawLines(self, head + K.Space("s"), low + foot + K.Space("m"))
end

-- A filled dialog takes the size of what it covers, now and whenever that changes. A drag changes it with each frame drawn: what is in
-- it is laid out at once, then at most every REST seconds, and for the last size. One under another filled dialog is not seen: it is laid
-- out when that one goes ( `owes` ).
function Dialog:FillWindow()
    if self.status ~= "open" then
        return
    end
    local w, h = sizeOver(self)
    self.frame:SetSize(w, h)
    if self.rests or not self.owes and w == self.width and h == self.tall then
        return
    end
    self.width, self.tall = w, h
    self.owes = self.children[1] and self.children[1].o.fill
    if self.owes then
        return
    end
    self.rests = true
    setWidths(self)
    self:Place()
    self:TellRoom()
    C_Timer.After(REST, function()
        self.rests = nil
        self:FillWindow()
    end)
end

--- Tells the caller how high the body can be, where the dialog's own height is fixed.
function Dialog:TellRoom()
    local o, high = self.o, self.high
    if self.built and o.onRoom and self.tall then
        local _, low, over, top = pads(self)
        o.onRoom(self.tall - top - low - over - self:Under() - (high[self.head] or 0) - (high[self.foot] or 0))
    end
end

-- What the player sizes the options window by reaches 25 into it, over the dialog's edge: there it lies over the dialog and under
-- its controls. Each dialog puts it back as it found it; levels are counted from the window's, which a click may raise.
local function raiseGrips(self)
    local host, under = self.host, self.host.frame:GetFrameLevel()
    self.found = {}
    for _, name in ipairs(GRIPS) do
        local grip = host[name]
        if grip then -- another addon's copy of AceGUI may lack one
            self.found[name] = grip:GetFrameLevel() - under
            grip:SetFrameLevel(self.frame:GetFrameLevel() + 1)
        end
    end
end

local function lowerGrips(self)
    for name, up in pairs(self.found or {}) do
        self.host[name]:SetFrameLevel(self.host.frame:GetFrameLevel() + up)
    end
end

-- A filled dialog's own frame begins under the options window's title plate, which it would cover. Beside the plate that window is dark
-- up to its metal by a texture on its own frame: over its backdrop's fill (BACKGROUND, 0), under its border (BORDER) and the plate
-- (OVERLAY; Blizzard_SharedXML/Backdrop.lua, NineSlice.lua). `dark`: a question darkens the sheet, so this too.
local function shadeInside(self, dark)
    local c, k = K.Color("bg"), dark and 1 - DIM or 1
    if self.ground then
        self.ground:SetColorTexture(c[1] * k, c[2] * k, c[3] * k, 1)
    end
end

local function drawInside(self)
    local shell, window, i = self.shell, self.window, WINDOW.under
    local t = shell.ground or shell.overlay:CreateTexture()
    shell.ground, self.ground = t, t
    t:SetParent(window)
    t:SetDrawLayer("BACKGROUND", 1)
    t:SetPoint("TOPLEFT", window, "TOPLEFT", i, -i)
    t:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -i, i)
    shadeInside(self)
    t:Show()
end

-- off that frame whole: it goes back to AceGUI's pool, and another addon may get it
local function clearInside(self)
    local t = self.shell.ground
    if t then
        t:Hide()
        t:ClearAllPoints()
        t:SetParent(self.shell.overlay)
    end
end

-- Opening ------------------------------------------------------------------------------------------------------------

local function refuse(o, how)
    if o.onCancel then
        o.onCancel(how)
    end
end

local function text(page, s, font, color)
    local t = AceGUI:Create("HekiliKitText")
    t:SetFontObject(font)
    t:SetColor(color)
    t:SetText(s)
    page:AddChild(t)
    return t
end

--- Opens a dialog and returns it. `o`: title, subtitle, notice (texts; notice also a Notice's options); width, height (nil: as high as its content);
--- fill (with a parent: as large as that window, over the options window as its inside, now and when it changes; onRoom tells it), tools = function(row, dlg), what the
--- caller puts at the end of the title's line;
--- parent (the window to cover: a frame, a widget with a `frame`, or an open dialog; nil: no overlay); build =
--- function(body, dlg) fills the body (a kit page); buttons = { { key, text, tip, accept, disabled, reason } } left to right:
--- an `accept` button accepts, another one cancels with its key; result = function(key) returns the result table (key:
--- the button pressed, nil when asked while open); getItem = function(key), what GetItem hands a copy of; onRoom = function(height), with a `height`: what is left for the body, told
--- once it is open and again when the notice or the buttons take more or less; onReadOnly = function(), after each
--- SetReadOnly; dismiss: a press on the dimmed area closes it; onAccept(result) and onCancel(how): exactly one of them, once.
--- `how`: the button's key, "escape", "close" (the corner button), "outside" (dismiss), "host_closed" (the window under it closed), "busy" (that
--- window has a dialog already: this open is refused), "error" (`build` raised), or what the caller gave Close. A
--- dialog refused, or ended by its own `build`, returns nil.
function K.Dialog.Open(o)
    -- a text box behind the dialog would keep every key (V91); before the checks: a box may commit now, and its caller act
    AceGUI:ClearFocus()
    local parent = o.parent
    local above = parent and parent.isKitDialog and parent or nil
    local window = above and above.frame or parent and (parent.frame or parent) or nil
    if (parent and not window) or (above and above.status ~= "open") or (window and not window:IsVisible()) then
        return refuse(o, "host_closed")
    end
    local siblings = above and above.children or open
    for _, d in ipairs(siblings) do
        if d.window == window then
            return refuse(o, "busy")
        end
    end

    local shell = tremove(shells) or newShell()
    local dlg = setmetatable({
        o = o,
        status = "open",
        readOnly = false,
        shell = shell,
        overlay = window and shell.overlay or nil,
        frame = shell.frame,
        window = window,
        siblings = siblings,
        host = o.fill and (above and above.host or not above and window and window.obj) or nil, -- the window at the bottom of them
        children = {},
        buttons = {},
        high = {}, -- each part's height
        width = o.width or WIDTH,
        tall = o.height,
    }, meta)
    dlg.inside = dlg.host and dlg.host.type == "Frame" -- AceGUI's: the options window
    if o.fill and window then
        dlg.width, dlg.tall = sizeOver(dlg)
    end
    shell.dlg = dlg

    local f = shell.frame
    f:ClearAllPoints()
    if window then
        local strata, level = window:GetFrameStrata(), levelOver(window, not above)
        local overlay = shell.overlay
        overlay:SetParent(window)
        overlay:ClearAllPoints()
        if dlg.inside and not above then -- its border, title plate and corner stay as they are
            overlay:SetPoint("TOPLEFT", window, "TOPLEFT", WINDOW.border, -WINDOW.title)
            overlay:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -WINDOW.border, WINDOW.foot)
        else
            overlay:SetAllPoints(window)
        end
        overlay:SetFrameStrata(strata)
        overlay:SetFrameLevel(level)
        f:SetParent(overlay)
        f:SetFrameStrata(strata)
        f:SetFrameLevel(level + 1)
        f:SetPoint("CENTER", overlay, "CENTER", 0, 0)
    else
        f:SetParent(UIParent)
        f:SetFrameStrata("DIALOG")
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    drawBox(dlg)
    local pad, _, _, top = pads(dlg)
    shell.x:ClearAllPoints()
    shell.x:SetPoint("TOPRIGHT", f, "TOPRIGHT", o.fill and 4 - pad or -2, o.fill and 5 - top or -2)
    shell.x:SetFrameLevel(f:GetFrameLevel() + 10) -- above the head

    local function place(w, _, h) -- a part laid out (its LayoutFinished): the others move with its height
        dlg.high[w] = h
        dlg:Place()
        if w ~= dlg.body then -- the body's own pass cannot start another one of it
            dlg:TellRoom()
        end
    end
    dlg.head = part(shell, "HekiliKitPage", { gap = "s", padding = { 0, CLOSE, 0, 0 } })
    local head = dlg.head
    if o.tools then -- one line: the title, what it is about, and the caller's own at its end
        head = AceGUI:Create("HekiliKitRow")
        head:SetStyle({ wrap = false, justify = "start", gap = "m" })
        dlg.head:AddChild(head)
    end
    if o.title then
        text(head, o.title, "GameFontNormalLarge", "gold")
    end
    if o.subtitle then
        dlg.sub = text(head, o.subtitle, o.tools and "GameFontHighlight" or "GameFontHighlightSmall", "dim")
    end
    if o.tools then
        local room = text(head, "", "GameFontHighlight", "dim")
        room:SetStyle({ grow = 1 })
        o.tools(head, dlg)
    end
    dlg:SetNotice(o.notice)
    dlg.body = part(shell, "HekiliKitPage")
    dlg.foot = part(shell, "HekiliKitRow", { justify = "end" })
    for _, b in ipairs(o.buttons or {}) do
        local w = AceGUI:Create("HekiliKitAnswer") -- red, as the game's own windows answer
        local rec = { key = b.key, accept = b.accept, disabled = b.disabled, reason = b.reason, widget = w }
        dlg.buttons[#dlg.buttons + 1] = rec
        w:SetText(b.text)
        w:SetAccent(o.fill and b.accept)
        w:SetDisabled(b.disabled, b.reason)
        w:SetCallback("OnClick", function()
            dlg:Press(rec.key)
        end)
        K.Tip(w, b.tip)
        dlg.foot:AddChild(w)
    end
    if o.build then
        local ok, err = pcall(o.build, dlg.body, dlg)
        if not ok then
            dlg:Close("error")
            geterrorhandler()(err)
        end
        if dlg.status ~= "open" then
            return nil -- it raised, or closed its own dialog
        end
    end
    for _, w in ipairs({ dlg.head, dlg.body, dlg.foot }) do
        w.LayoutFinished = place
    end
    setWidths(dlg)
    dlg.built = true
    dlg:Place()
    dlg:TellRoom()

    -- only now: a dialog that raised an error above is never closed, so nothing would lower the grips or take the texture off
    if dlg.inside then
        raiseGrips(dlg)
    end
    if above and above.inside then
        dlg.ground = above.ground
        shadeInside(dlg, not dlg.inside)
    elseif dlg.inside then
        drawInside(dlg)
    end
    siblings[#siblings + 1] = dlg
    propagate(shell, true)
    f:EnableKeyboard(shell.passes == true) -- opened in combat on a new frame: no keys rather than all of them
    if window then
        shell.overlay:Show()
    end
    f:Show()
    return dlg
end

-- While open ---------------------------------------------------------------------------------------------------------

--- Another subtitle than the one it opened with (what the dialog is about has changed).
function Dialog:SetSubtitle(s)
    if self.head and self.sub then
        self.sub:SetText(s)
    end
end

--- The banner under the title: a text, or a Notice's options ({ text, tone, action }); nil takes it away.
function Dialog:SetNotice(s)
    if not self.head then
        return -- closed
    end
    if s and not self.notice then
        self.notice = AceGUI:Create("HekiliKitNotice")
        self.head:AddChild(self.notice)
    end
    if self.notice then
        K.SetHidden(self.notice, not s)
    end
    if s then
        self.notice:SetOptions(type(s) == "table" and s or { text = s })
    end
end

local function gate(self, rec)
    local closed = rec.accept and self.readOnly
    rec.widget:SetDisabled(
        rec.disabled or closed or false,
        rec.disabled and rec.reason or closed and self.readOnlyReason
    )
end

--- Changes a button: { disabled, with its reason; tip } (a key left out stays).
function Dialog:SetButton(key, o)
    for _, rec in ipairs(self.buttons) do
        if rec.key == key then
            if o.disabled ~= nil then
                rec.disabled, rec.reason = o.disabled, o.reason
            end
            if o.tip ~= nil then
                K.Tip(rec.widget, o.tip)
            end
            gate(self, rec)
        end
    end
end

-- Turns off what the player can change in `w` and under it, or gives it back its own state; `held`: { [widget] = { off, reason, and
-- the reason it had once it was off for this } } of those off already, `now` the new one. Another reason than that one: its caller
-- has turned it off since, and that is its own state. A field's own buttons are the field's.
local function lock(self, w, held, now)
    local was = held[w]
    if w.SetDisabled and self.readOnly then
        now[w] = w.disabled and was and was[3] == w.reason and was or { w.disabled and true or false, w.reason }
        w:SetDisabled(true, self.readOnlyReason)
        now[w][3] = w.reason
    elseif w.SetDisabled and was then
        w:SetDisabled(was[1], was[2])
    end
    if not w.SetDisabled or w.type == "HekiliKitList" then
        for _, child in ipairs(w.children or {}) do
            lock(self, child, held, now)
        end
    end
end

--- Read only: every accept button and every control of the body off, `notice` in the notice line and as their reason; off
--- again each has the state it had. A box being typed in is left first, so what it says counts. A caller that builds or
--- turns on controls meanwhile calls Lock.
function Dialog:SetReadOnly(flag, notice)
    if self.status == "open" then
        AceGUI:ClearFocus()
    end
    if self.status ~= "open" then
        return
    end
    self.readOnly = flag and true or false
    self.readOnlyReason = type(notice) == "table" and notice.text or notice
    for _, rec in ipairs(self.buttons) do
        gate(self, rec)
    end
    self:Lock()
    self:SetNotice(self.readOnly and notice or self.o.notice)
    if self.o.onReadOnly then
        self.o.onReadOnly()
    end
end

--- What the caller built or turned on while the dialog is read only goes off too.
function Dialog:Lock()
    local now = {}
    lock(self, self.body, self.held or {}, now)
    self.held = now
end

--- Whether the player fights, for a caller that asks the client nothing itself.
function Dialog:InCombat()
    return InCombatLockdown() and true or false
end

--- Open: the result as it is now; accepted: the accepted one; else nil. Always a copy.
function Dialog:GetResult()
    if self.status == "open" then
        return self.o.result and copy(self.o.result())
    end
    return copy(self.result)
end

--- A copy of the caller's item with `key`, as `getItem` of the options finds it; nil once closed.
function Dialog:GetItem(key)
    return self.status == "open" and self.o.getItem and copy(self.o.getItem(key)) or nil
end

-- Closing: one guarded exit ------------------------------------------------------------------------------------------

local function finish(self, status, how, result)
    for i = #self.children, 1, -1 do -- the innermost first: a nested dialog tells its caller before this one does
        local child = self.children[i]
        if child then
            child:Close("host_closed")
        end
    end
    if self.status ~= "open" then
        return -- a child's caller closed this one from its callback
    end
    local shell, o = self.shell, self.o
    self.leaving = true
    shell.overlay:Hide()
    shell.frame:Hide()
    lowerGrips(self)
    shadeInside(self)
    clearInside(self)
    self.status, self.how, self.result = status, how, result
    for i, d in ipairs(self.siblings) do
        if d == self then
            tremove(self.siblings, i)
            break
        end
    end
    if o.parent and o.parent.owes then
        o.parent:FillWindow()
    end
    local ok, err = true, nil
    if status == "accepted" then
        if o.onAccept then
            ok, err = pcall(o.onAccept, copy(result))
        end
    elseif o.onCancel then
        ok, err = pcall(o.onCancel, how)
    end
    -- released: every field cleared (the results too), the widgets to AceGUI, the frames to the pool
    local parts = { self.head, self.body, self.foot }
    for k in pairs(self) do
        self[k] = nil
    end
    self.buttons, self.children = {}, {}
    for _, w in ipairs(parts) do
        AceGUI:Release(w)
    end
    shell.overlay:ClearAllPoints()
    shell.overlay:SetParent(UIParent)
    shell.frame:SetParent(UIParent)
    shell.dlg = nil
    if shell.passes then
        shells[#shells + 1] = shell
    else
        passLater(shell, function()
            shells[#shells + 1] = shell
        end)
    end
    if not ok then
        geterrorhandler()(err)
    end
end

--- Closes the dialog as cancelled; `how` tells the caller why ("closed" when not given). Nothing happens on a closed one.
function Dialog:Close(how)
    if self.status == "open" then
        finish(self, "cancelled", how or "closed")
    end
end

--- Presses the button `key`, as a click does (Enter in a dialog's one text box): nothing when it is off.
function Dialog:Press(key)
    if self.status ~= "open" then
        return
    end
    for _, rec in ipairs(self.buttons) do
        if rec.key == key and not rec.disabled and not (rec.accept and self.readOnly) then
            if rec.accept then
                AceGUI:ClearFocus() -- a box counts when it is left, and may close Accept
                if rec.disabled then
                    return
                end
                finish(self, "accepted", key, self.o.result and copy(self.o.result(key)) or nil)
            else
                self:Close(key)
            end
            return
        end
    end
end

-- Prompt -------------------------------------------------------------------------------------------------------------

K.Prompt = {}

--- A question with a few buttons and, when asked for, one text box or one drop-down. `o`: title, text; input = { value,
--- validate, placeholder } or nil; pick = { label, items = { text, ... }, value (nil: the first) } or nil; choices = { { key, text, tip, accept } } left to right (accept false: it cancels with its key);
--- parent, width; onAccept({ choice, text, pick }) and onCancel(how), exactly one of them. Enter in the box presses the first
--- accepting choice; while the text is not valid the accepting ones are off. Read back on the dialog: status, how,
--- `choice` (once accepted) and `text`.
function K.Prompt.Open(o)
    local field, list, first, dialog
    local buttons = {}
    for i, c in ipairs(o.choices) do
        local accept = c.accept ~= false
        buttons[i] = { key = c.key, text = c.text, tip = c.tip, accept = accept }
        first = first or accept and c.key or nil
    end
    local function follow(dlg)
        dlg.text = field.value
        for _, b in ipairs(buttons) do
            if b.accept then
                dlg:SetButton(b.key, { disabled = not field.valid, reason = field.message })
            end
        end
    end
    dialog = K.Dialog.Open({
        title = o.title,
        width = o.width,
        parent = o.parent,
        buttons = buttons,
        build = function(body, dlg)
            if o.text then
                text(body, o.text, "GameFontHighlight", "text")
            end
            if o.input then
                field = AceGUI:Create("HekiliKitInput")
                body:AddChild(field) -- first: released with the body when the caller's validate raises
                field:SetOptions({
                    value = o.input.value,
                    validate = o.input.validate,
                    placeholder = o.input.placeholder,
                    onChange = function()
                        follow(dlg)
                    end,
                })
                field:SetCallback("OnEnterPressed", function()
                    dlg:Press(first)
                end)
                follow(dlg)
            end
            if o.pick then
                local row = AceGUI:Create("HekiliKitRow")
                row:SetStyle({ wrap = false, justify = "start", align = "center", gap = "m" })
                body:AddChild(row)
                text(row, o.pick.label, "GameFontHighlight", "gold")
                list = AceGUI:Create("HekiliKitChoice")
                row:AddChild(list)
                local texts = {}
                for _, item in ipairs(o.pick.items) do
                    texts[item] = item
                end
                list:SetBare(true)
                list:SetLabel(o.pick.label)
                list:SetList(texts, o.pick.items)
                list:SetValue(o.pick.value or o.pick.items[1])
            end
        end,
        result = function(key)
            return { choice = key, text = field and field.value or nil, pick = list and list.value or nil }
        end,
        onAccept = function(r)
            dialog.choice = r.choice
            if o.onAccept then
                o.onAccept(r)
            end
        end,
        onCancel = o.onCancel,
    })
    return dialog
end
