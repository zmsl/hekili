-- wowui/keys.lua: keyboard focus and key dispatch (an area: W.use("keys"), after "frames").
--   * Focus: EditBox:SetFocus / ClearFocus / HasFocus; one box holds it; the box that loses it gets
--     OnEditFocusLost, the one that gains it OnEditFocusGained. Hiding the focused box (or a parent) clears it.
--   * W.key(key): a focused EditBox takes every key: its own OnKeyDown(key), then ENTER -> OnEnterPressed, ESCAPE ->
--     OnEscapePressed, TAB -> OnTabPressed, SPACE -> OnSpacePressed, an arrow -> OnArrowPressed(key), a character key
--     (one character, or SPACE) -> OnChar in lower case with the text change, then OnKeyUp(key); nothing else sees the
--     key. A handler that drops the focus ends the press. Without focus the
--     visible keyboard-enabled frames with an OnKeyDown get it top first (strata, then level, a later frame first on
--     a tie); after each handler the frame's propagation flag (SetPropagateKeyboardInput, read after the handler, as
--     a dialog sets it for the key it was given) decides: off, the key stops there; on, it goes on down and finally to
--     the game's bindings. An ESCAPE that reaches the game closes every shown frame named in the global
--     UISpecialFrames list (live 12-21: it hides every listed frame, not one).
--     Returns { to = { frames given the key }, game = true when the bindings got it, closed = { frames Escape hid } }.
--   * W.type(text): the press of each character's key in the focused box: OnKeyDown (the character in upper case; the
--     base key of a shifted symbol is not modelled), OnChar(c), appended to its text, OnTextChanged(true), OnKeyUp. A
--     program's SetText on an EditBox fires OnTextChanged(false). The caret is not modelled (text is appended).
-- Live 2026-12-21: the dialog's own OnKeyDown takes Escape and propagates the rest; a focused box gets OnKeyDown, then
-- the key's own handler (Tab, Enter, Escape, Left, characters), and the dialog's OnKeyDown gets none of them, so the
-- first Escape leaves the box and the next one reaches the dialog.
-- Assumed, not probed: top first among several propagating frames (so nested dialogs too), a hidden box losing focus,
-- Right / Up / Down as Left, OnSpacePressed before OnChar, OnTextChanged before OnKeyUp, a press ended by a handler that
-- drops the focus, and Escape in combat (no combat restriction is modelled).
-- "Keyboard-enabled" means an explicit EnableKeyboard(true): whether the client enables it when an OnKeyDown script is
-- set is not probed (a control that relied on that fails here, the safe direction).
local input = require((...):gsub("[^.]+$", "input"))

local K = {}

local BOX_KEYS = {
	ENTER = "OnEnterPressed",
	ESCAPE = "OnEscapePressed",
	TAB = "OnTabPressed",
	SPACE = "OnSpacePressed",
	LEFT = "OnArrowPressed",
	RIGHT = "OnArrowPressed",
	UP = "OnArrowPressed",
	DOWN = "OnArrowPressed",
}

function K.install(W, o)
	assert(W.installed.frames, "wowui: install the frames area before keys (it reads visibility and draw order)")
	local host, methods, set = W.host, W.methods, W.set
	local focus

	local function fire(f, script, ...)
		local s = rawget(f, "__scripts")
		local fn = s and s[script]
		if fn then
			fn(f, ...)
			return true
		end
		return false
	end
	local function lose()
		local f = focus
		if f then
			focus = nil
			fire(f, "OnEditFocusLost")
		end
	end
	set("SetFocus", function(self)
		if focus == self then
			return
		end
		lose()
		focus = self
		fire(self, "OnEditFocusGained")
	end)
	set("ClearFocus", function(self)
		if focus == self then
			lose()
		end
	end)
	set("HasFocus", function(self)
		return focus == self
	end)
	for _, k in ipairs({ "Hide", "SetParent" }) do -- the client clears the focus of a box that stops being visible
		local own = methods[k]
		set(k, function(self, ...)
			local r = own(self, ...)
			if focus and not methods.IsVisible(focus) then
				lose()
			end
			return r
		end)
	end
	local setText = methods.SetText
	set("SetText", function(self, ...) -- an EditBox's SetText fires OnTextChanged(false), as the client's does
		local r = setText(self, ...)
		if rawget(self, "__stub") == "EditBox" then
			fire(self, "OnTextChanged", false)
		end
		return r
	end)
	set("EnableKeyboard", function(self, on)
		rawset(self, "__keyboard", on and true or nil)
	end)
	set("IsKeyboardEnabled", function(self)
		return rawget(self, "__keyboard") == true
	end)
	set("SetPropagateKeyboardInput", function(self, on)
		rawset(self, "__propagate", on and true or false)
	end)
	set("GetPropagateKeyboardInput", function(self)
		return rawget(self, "__propagate") == true
	end)

	--- The focused EditBox, or nil.
	function W.focus()
		return focus
	end

	-- one key in the focused box: `c` the character it types, if any
	local function press(key, c)
		local f = focus
		fire(f, "OnKeyDown", key)
		local script = BOX_KEYS[key]
		if script and focus == f then
			if script == "OnArrowPressed" then
				fire(f, script, key)
			else
				fire(f, script)
			end
		end
		if c and focus == f then
			fire(f, "OnChar", c)
			setText(f, methods.GetText(f) .. c)
			fire(f, "OnTextChanged", true)
		end
		if focus then
			fire(focus, "OnKeyUp", key)
		end
	end

	function W.key(key)
		local out = { to = {}, closed = {}, game = false }
		if focus then
			out.to[1] = focus
			press(key, key == "SPACE" and " " or #key == 1 and key:lower() or nil)
			return out
		end
		local list = {}
		for i, f in ipairs(host.frames) do
			if rawget(f, "__keyboard") and rawget(f, "__scripts") and f.__scripts.OnKeyDown and methods.IsVisible(f) then
				local s, l = input.DrawOrder(f)
				list[#list + 1] = { f = f, s = s, l = l, i = i }
			end
		end
		table.sort(list, function(a, b)
			if a.s ~= b.s then
				return a.s > b.s
			end
			if a.l ~= b.l then
				return a.l > b.l
			end
			return a.i > b.i
		end)
		for _, e in ipairs(list) do
			if methods.IsVisible(e.f) then -- an earlier handler may have hidden it
				out.to[#out.to + 1] = e.f
				fire(e.f, "OnKeyDown", key)
				if rawget(e.f, "__propagate") ~= true then
					return out
				end
			end
		end
		out.game = true
		local special = key == "ESCAPE" and host.lookup and host.lookup.UISpecialFrames
		for _, name in ipairs(special or {}) do
			local f = host.lookup[name]
			if f and methods.IsShown(f) then
				methods.Hide(f)
				out.closed[#out.closed + 1] = f
			end
		end
		return out
	end

	function W.type(text)
		for c in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
			assert(focus, "wowui: W.type needs a focused EditBox")
			press(c == " " and "SPACE" or c:upper(), c)
		end
	end
end

return K
