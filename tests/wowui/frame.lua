-- tests/wowui/frame.lua (POC): opt-in recording + live geometry for a host's stub frames. Generic: it names no addon
-- module. `W.install(methods, o)` assigns into the host's shared stub method table, so nothing changes unless a
-- spec calls it. The accessors below (lastCall .. PF.Backdrop) are COPIED from tbc-new addon/test/ui_preview_frame.lua
-- (MIT, zmsl); the recorder, the live getters and PF.TextSize are new.
local R = require("wowui.render")

local PF = {}

local getinfo = type(debug) == "table" and type(debug.getinfo) == "function" and debug.getinfo or nil

------------------------------------------------------------------------------------------
-- Readers over the recorded call log
------------------------------------------------------------------------------------------

-- The last call to `method`, or nil. Calls are `{ method = name, a, b, c, d, e }`.
local function lastCall(object, method, after)
	local calls = object and rawget(object, "__calls")
	if calls == nil then
		return nil
	end
	for i = #calls, (after or 0) + 1, -1 do
		if calls[i].method == method then
			return calls[i], i
		end
	end
	return nil
end
PF.LastCall = lastCall

local function lastIndexOf(object, method)
	local _, index = lastCall(object, method)
	return index or 0
end

-- SetFrameStrata / SetFrameLevel, or nil when the object never set one (it inherits).
function PF.Strata(object)
	local call = lastCall(object, "SetFrameStrata")
	return call and call[1] or nil
end

function PF.Level(object)
	local call = lastCall(object, "SetFrameLevel")
	return call and tonumber(call[1]) or nil
end

function PF.Scale(object)
	local call = lastCall(object, "SetScale")
	return call and tonumber(call[1]) or nil
end

-- SetAllPoints(relativeTo), but only when a later ClearAllPoints has not undone it. Returns
-- the relative object (or true, meaning "the parent") when it is live, else nil.
function PF.AllPoints(object)
	local call, index = lastCall(object, "SetAllPoints")
	if call == nil then
		return nil
	end
	if lastIndexOf(object, "ClearAllPoints") > index then
		return nil
	end
	-- A SetPoint after a SetAllPoints wins in the client too; __points is the live list.
	local points = rawget(object, "__points")
	if points ~= nil and #points > 0 then
		return nil
	end
	return call[1] or true
end

-- SetTexCoord(left, right, top, bottom) or the eight-argument (ULx, ULy, ...) form, which the
-- toolkit does not use. Returns four numbers, or nil.
function PF.TexCoord(object)
	local call = lastCall(object, "SetTexCoord")
	if call == nil then
		return nil
	end
	local l, r, t, b = call[1], call[2], call[3], call[4]
	if type(l) ~= "number" or type(r) ~= "number" or type(t) ~= "number" or type(b) ~= "number" then
		return nil
	end
	return l, r, t, b
end

function PF.JustifyH(object)
	local call = lastCall(object, "SetJustifyH")
	return call and call[1] or nil
end

function PF.JustifyV(object)
	local call = lastCall(object, "SetJustifyV")
	return call and call[1] or nil
end

-- SetWordWrap(false) is the interesting one: it means "one line, clip".
function PF.WordWrap(object)
	local call = lastCall(object, "SetWordWrap")
	if call == nil then
		return nil
	end
	return call[1] and true or false
end

function PF.Desaturated(object)
	local call = lastCall(object, "SetDesaturated")
	if call == nil then
		return false
	end
	return call[1] and true or false
end

-- SetTextInsets(left, right, top, bottom).
function PF.TextInsets(object)
	local call = lastCall(object, "SetTextInsets")
	if call == nil then
		return nil
	end
	return call[1] or 0, call[2] or 0, call[3] or 0, call[4] or 0
end

-- The harness collapses SetColorTexture, SetVertexColor and SetTextColor onto one __color
-- field, so read the two texture ones apart: a texture can be a flat fill AND a tinted image.
local function colorFrom(object, method)
	local call = lastCall(object, method)
	if call == nil then
		return nil
	end
	local r, g, b, a = call[1], call[2], call[3], call[4]
	if type(r) ~= "number" then
		return nil
	end
	return { r, g, b or 0, a == nil and 1 or a }
end

function PF.ColorTexture(object)
	return colorFrom(object, "SetColorTexture")
end

function PF.VertexColor(object)
	return colorFrom(object, "SetVertexColor")
end

function PF.TextColor(object)
	return colorFrom(object, "SetTextColor")
end

-- SetBackdrop{ bgFile, edgeFile, insets = { ... } }. Nothing under ui/ uses it today (the
-- toolkit draws its own fills, see ui/widgets.lua's note 9); the reader is here so a preview
-- of a future widget that does still renders something.
function PF.Backdrop(object)
	local call = lastCall(object, "SetBackdrop")
	if call == nil or type(call[1]) ~= "table" then
		return nil
	end
	local spec = call[1]
	local insets = type(spec.insets) == "table" and spec.insets or {}
	return {
		bgFile = spec.bgFile,
		edgeFile = spec.edgeFile,
		edgeSize = spec.edgeSize,
		insets = { left = insets.left or 0, right = insets.right or 0, top = insets.top or 0, bottom = insets.bottom or 0 },
		color = colorFrom(object, "SetBackdropColor"),
		borderColor = colorFrom(object, "SetBackdropBorderColor"),
	}
end

function PF.Order(object)
	return (object and rawget(object, "__order")) or 0
end
function PF.Sublevel()
	return 0
end
function PF.WidgetKind(object)
	local obj = object and rawget(object, "obj") -- AceGUI's widget back-reference
	return type(obj) == "table" and rawget(obj, "type") or nil
end
function PF.Site()
	return nil, nil
end
-- The host's own text measure (Hekili: H.FontMetrics); nil falls back to the solver's estimate.
function PF.TextSize(object, width)
	local m = getmetatable(object)
	if not (m and m.__index) then
		return nil
	end
	return object:GetUnboundedStringWidth(), object:GetStringHeight()
end

local M = {}

-- The client's cosmetic calls the renderer reads back through lastCall.
local LOGGED = {
	"SetFrameStrata", "SetFrameLevel", "SetAllPoints", "ClearAllPoints", "SetTexCoord", "SetJustifyH", "SetJustifyV",
	"SetWordWrap", "SetDesaturated", "SetTextInsets", "SetColorTexture", "SetVertexColor", "SetTextColor",
	"SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "SetScale",
}

--- Installs the recorder and the live getters into `methods` (the host's shared stub method table).
--- o = { frames (the host's creation-ordered list), create(kind, name, parent) (the host's frame factory), root (the
--- UIParent stub), lookup (global names: the addon env), rootWidth, rootHeight, onRead(method, object, ...) }.
--- Returns W with W.scene() (the live scene), W.rect(object), W.dirty().
--- shortcut: any recorded mutation drops the whole scene (re-solve on the next read); upgrade to per-subtree
--- invalidation if a big page makes reads slow.
function M.install(methods, o)
	local W = { PF = PF } -- one per install: two geometry instances never share a scene
	local prev, scene = {}, nil
	for _, k in ipairs({ "SetWidth", "SetHeight", "SetSize", "SetText", "Show", "Hide", "SetParent" }) do
		prev[k] = rawget(methods, k)
	end
	local rootH = o.rootHeight or 768
	local function dirty()
		scene = nil
	end
	function W.dirty()
		scene = nil
	end
	local function log(self, method, ...)
		local calls = rawget(self, "__calls")
		if not calls then
			calls = {}
			rawset(self, "__calls", calls)
		end
		calls[#calls + 1] = { method = method, ... }
	end
	for _, k in ipairs(LOGGED) do
		methods[k] = function(self, ...)
			log(self, k, ...)
			dirty()
			return self
		end
	end
	local function values(self)
		local v = rawget(self, "__values")
		if not v then
			v = {}
			rawset(self, "__values", v)
		end
		return v
	end
	local setStrata, setLevel = methods.SetFrameStrata, methods.SetFrameLevel
	function methods.SetFrameStrata(self, s)
		values(self).strata = s
		return setStrata(self, s)
	end
	function methods.SetFrameLevel(self, l)
		values(self).level = l
		return setLevel(self, l)
	end
	function methods.SetPoint(self, point, ...)
		local pts = rawget(self, "__points")
		if not pts then
			pts = {}
			rawset(self, "__points", pts)
		end
		local p = { point, ... }
		for i = 1, #pts do -- the client replaces a point of the same name
			if pts[i][1] == point then
				pts[i] = p
				dirty()
				return
			end
		end
		pts[#pts + 1] = p
		dirty()
	end
	local clear = methods.ClearAllPoints
	function methods.ClearAllPoints(self)
		rawset(self, "__points", nil)
		return clear(self)
	end
	function methods.SetAllPoints(self, rel)
		rawset(self, "__points", { { "TOPLEFT", rel, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0 } })
		dirty()
	end
	local function chain(k, self, ...)
		dirty()
		if prev[k] then
			return prev[k](self, ...)
		end
		return self
	end
	function methods.SetWidth(self, w)
		rawset(self, "__width", w)
		return chain("SetWidth", self, w)
	end
	function methods.SetHeight(self, h)
		rawset(self, "__height", h)
		return chain("SetHeight", self, h)
	end
	function methods.SetSize(self, w, h)
		methods.SetWidth(self, w)
		methods.SetHeight(self, h)
	end
	function methods.SetText(self, t) -- a font string's measured size moves its dependants
		rawset(self, "__text", t ~= nil and tostring(t) or nil)
		return chain("SetText", self, t)
	end
	function methods.GetText(self)
		return rawget(self, "__text") or ""
	end
	function methods.Show(self)
		rawset(self, "__shown", true)
		return chain("Show", self)
	end
	function methods.Hide(self)
		rawset(self, "__shown", false)
		return chain("Hide", self)
	end
	function methods.SetShown(self, on)
		return on and methods.Show(self) or methods.Hide(self)
	end
	function methods.IsShown(self)
		return rawget(self, "__shown") ~= false
	end
	function methods.IsVisible(self)
		local node = self
		while node do
			if rawget(node, "__shown") == false then
				return false
			end
			node = rawget(node, "__parent")
		end
		return true
	end
	function methods.SetParent(self, p)
		rawset(self, "__parent", p)
		return chain("SetParent", self, p)
	end
	function methods.EnableMouse(self, on)
		rawset(self, "__mouse", on and true or false)
	end
	function methods.IsMouseEnabled(self)
		return rawget(self, "__mouse") == true
	end
	local function region(kind)
		return function(self, name, layer)
			local r = o.create(kind, type(name) == "string" and name or nil, self)
			rawset(r, "__kind", kind)
			rawset(r, "__layer", layer)
			return r
		end
	end
	methods.CreateFontString, methods.CreateTexture = region("FontString"), region("Texture")

	function W.scene()
		if not scene then
			for i, f in ipairs(o.frames) do -- a frame's kind is the CreateFrame type its stub was named for
				if not rawget(f, "__kind") then
					rawset(f, "__kind", rawget(f, "__stub"))
				end
				rawset(f, "__order", i)
			end
			scene = R.Solve({ Frames = function()
				return o.frames
			end }, PF, {
				lazy = true,
				root = o.root,
				lookup = o.lookup,
				rootWidth = o.rootWidth,
				rootHeight = rootH,
			})
		end
		return scene
	end
	function W.rect(object)
		return W.scene().rectOf(object)
	end
	local function read(name, object, ...)
		if o.onRead then
			o.onRead(name, object, ...)
		end
		return ...
	end
	-- the client's getters, y up from the bottom of the screen; an object with no anchor answers nil for its edges
	local function edges(self)
		local r = W.rect(self)
		if r.failed or not r.placed then
			return nil
		end
		return r.left, r.left + r.width, rootH - r.top, rootH - r.top - r.height
	end
	function methods.GetLeft(self)
		return read("GetLeft", self, (edges(self)))
	end
	function methods.GetRight(self)
		return read("GetRight", self, (select(2, edges(self))))
	end
	function methods.GetTop(self)
		return read("GetTop", self, (select(3, edges(self))))
	end
	function methods.GetBottom(self)
		return read("GetBottom", self, (select(4, edges(self))))
	end
	function methods.GetWidth(self)
		local r = W.rect(self)
		return read("GetWidth", self, r.widthKnown and r.width or rawget(self, "__width") or 0)
	end
	function methods.GetHeight(self)
		local r = W.rect(self)
		return read("GetHeight", self, r.heightKnown and r.height or rawget(self, "__height") or 0)
	end
	function methods.GetSize(self)
		return methods.GetWidth(self), methods.GetHeight(self)
	end
	function methods.GetRect(self)
		local l, _, _, b = edges(self)
		if not l then
			return read("GetRect", self, nil)
		end
		return read("GetRect", self, l, b, methods.GetWidth(self), methods.GetHeight(self))
	end
	function methods.GetCenter(self)
		local l, r, t, b = edges(self)
		if not l then
			return read("GetCenter", self, nil)
		end
		return read("GetCenter", self, (l + r) / 2, (t + b) / 2)
	end
	function methods.GetNumPoints(self)
		return #(rawget(self, "__points") or {})
	end
	function methods.GetPoint(self, i)
		local p = (rawget(self, "__points") or {})[i or 1]
		if not p then
			return nil
		end
		local n = R.NormalizePoint(p[1], p[2], p[3], p[4], p[5])
		return n.point, n.relativeTo, n.relativePoint, n.x, n.y
	end
	--- The client's OnSizeChanged, which it fires a frame after a size changes: every shown frame whose solved size
	--- differs from the size it last reported gets OnSizeChanged(w, h); repeated until nothing moves (max `passes`).
	--- Returns the passes taken. shortcut: whole-tree scan per pass; upgrade to a dirty list if slow.
	function W.settle(passes)
		for pass = 1, passes or 10 do
			local moved = false
			for _, f in ipairs(o.frames) do
				local fn = rawget(f, "__scripts") and f.__scripts.OnSizeChanged
				if fn and methods.IsVisible(f) then
					local r = W.rect(f)
					local w, h = r.widthKnown and r.width or 0, r.heightKnown and r.height or 0
					local last = rawget(f, "__reported")
					if not last or last[1] ~= w or last[2] ~= h then
						rawset(f, "__reported", { w, h })
						local ok, err = pcall(fn, f, w, h) -- POC: a handler that needs more of the client is reported
						if not ok then
							W.settleErrors = W.settleErrors or {}
							W.settleErrors[#W.settleErrors + 1] = tostring(err)
						end
						moved = true
					end
				end
			end
			if not moved then
				return pass
			end
		end
		return false
	end
	return W
end

return M
