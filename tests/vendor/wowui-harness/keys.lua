-- wowui/keys.lua: keyboard focus and key dispatch (an area: W.use("keys"), after "frames").
--   * Focus: EditBox:SetFocus / ClearFocus / HasFocus; one box holds it; the box that loses it gets
--     OnEditFocusLost, the one that gains it OnEditFocusGained. Hiding the focused box (or a parent) clears it.
--   * W.key(key): a focused EditBox takes every key: ENTER -> OnEnterPressed, ESCAPE -> OnEscapePressed, TAB ->
--     OnTabPressed, SPACE -> OnSpacePressed, after its own OnKeyDown; nothing else sees the key. Without focus the
--     visible keyboard-enabled frames with an OnKeyDown get it top first (strata, then level, a later frame first on
--     a tie); after each handler the frame's propagation flag (SetPropagateKeyboardInput, read after the handler, as
--     a dialog sets it for the key it was given) decides: off, the key stops there; on, it goes on down and finally to
--     the game's bindings. An ESCAPE that reaches the game closes every shown frame named in the global
--     UISpecialFrames list (live 12-21: it hides every listed frame, not one).
--     Returns { to = { frames given the key }, game = true when the bindings got it, closed = { frames Escape hid } }.
--   * W.type(text): each character to the focused box: OnChar(c), appended to its text, OnTextChanged(true). A
--     program's SetText on an EditBox fires OnTextChanged(false). The caret is not modelled (text is appended).
-- Modelled from the client's documented rules and the 12-21 spike (Escape taken by the dialog's own OnKeyDown, the
-- rest propagated), not from a client trace: the order among several propagating frames is assumed top first.
local input = require((...):gsub("[^.]+$", "input"))

local K = {}

local BOX_KEYS = {
	ENTER = "OnEnterPressed",
	ESCAPE = "OnEscapePressed",
	TAB = "OnTabPressed",
	SPACE = "OnSpacePressed",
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

	function W.key(key)
		local out = { to = {}, closed = {}, game = false }
		if focus then
			out.to[1] = focus
			fire(focus, "OnKeyDown", key)
			if BOX_KEYS[key] then
				fire(focus, BOX_KEYS[key])
			end
			if focus then
				fire(focus, "OnKeyUp", key)
			end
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
		local f = assert(focus, "wowui: W.type needs a focused EditBox")
		for c in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
			fire(f, "OnChar", c)
			setText(f, methods.GetText(f) .. c)
			fire(f, "OnTextChanged", true)
		end
	end
end

return K
