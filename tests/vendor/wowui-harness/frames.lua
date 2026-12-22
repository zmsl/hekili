-- wowui/frames.lua: the recorder and the live getters (an area: W.use("frames", { onRead = fn })). Records SetPoint
-- (a point of the same name replaced, as the client does), ClearAllPoints, SetAllPoints, sizes, Show/Hide/SetShown,
-- SetParent, strata/level, EnableMouse, region kinds, and a `__calls` log of the cosmetic setters for the renderer;
-- answers GetLeft/Right/Top/Bottom/Width/Height/Size/Rect/Center/GetPoint from the solver (geometry.lua), solved on
-- demand per object and dropped on any recorded mutation. Install it after the text area (it chains SetWidth/SetText).
-- The readers lastCall .. PF.Backdrop are COPIED from tbc-new addon/test/ui_preview_frame.lua (MIT, written by zmsl
-- alone); the recorder, the getters and the spacing queries (rect, inset, gap) are new.
local G = require((...):gsub("[^.]+$", "geometry"))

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
-- toolkit drew its own fills); the reader is here so a preview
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


local M = { PF = PF }

-- The client's cosmetic calls the renderer reads back through lastCall.
local LOGGED = {
	"SetFrameStrata", "SetFrameLevel", "SetAllPoints", "ClearAllPoints", "SetTexCoord", "SetJustifyH", "SetJustifyV",
	"SetWordWrap", "SetDesaturated", "SetTextInsets", "SetColorTexture", "SetVertexColor", "SetTextColor",
	"SetBackdrop", "SetBackdropColor", "SetBackdropBorderColor", "SetScale",
}

--- o = { onRead(method, object, ...) (every live getter's answer, for a test that counts readbacks) }.
--- Adds to W: scene(), solved(object) (the solver's raw record), rect, inset, gap, dirty(), PF.
--- shortcut: any recorded mutation drops the whole scene (re-solve on the next read); upgrade to per-subtree
--- invalidation if a big page makes reads slow.
function M.install(W, o)
	local host, methods, set = W.host, W.methods, W.set
	local pf = setmetatable({}, { __index = PF }) -- per install: two instances never share a text measure
	W.PF = pf
	local prev, scene = {}, nil
	for _, k in ipairs({ "SetWidth", "SetHeight", "SetText", "Show", "Hide", "SetParent", "SetWordWrap" }) do
		prev[k] = rawget(methods, k)
	end
	local function rootH() -- the root's live height: a resized screen moves every y-up getter
		return rawget(host.root, "__height") or host.rootHeight or 768
	end
	local function dirty()
		scene = nil
	end
	W.dirty = dirty
	local function log(self, method, ...)
		local calls = rawget(self, "__calls")
		if not calls then
			calls = {}
			rawset(self, "__calls", calls)
		end
		calls[#calls + 1] = { method = method, ... }
	end
	for _, k in ipairs(LOGGED) do
		local own = prev[k]
		set(k, function(self, ...)
			log(self, k, ...)
			dirty()
			if own then -- the text area's SetWordWrap keeps its own state
				return own(self, ...)
			end
			return self
		end)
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
	set("SetFrameStrata", function(self, s)
		values(self).strata = s
		return setStrata(self, s)
	end)
	set("SetFrameLevel", function(self, l)
		values(self).level = l
		return setLevel(self, l)
	end)
	set("SetPoint", function(self, point, ...)
		local pts = rawget(self, "__points")
		if not pts then
			pts = {}
			rawset(self, "__points", pts)
		end
		local p = { point, ... }
		dirty()
		for i = 1, #pts do -- the client replaces a point of the same name
			if pts[i][1] == point then
				pts[i] = p
				return
			end
		end
		pts[#pts + 1] = p
	end)
	local clear = methods.ClearAllPoints
	set("ClearAllPoints", function(self)
		rawset(self, "__points", nil)
		return clear(self)
	end)
	set("SetAllPoints", function(self, rel)
		rawset(self, "__points", { { "TOPLEFT", rel, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0 } })
		dirty()
	end)
	local function chain(k, self, ...)
		dirty()
		if prev[k] then
			return prev[k](self, ...)
		end
		return self
	end
	set("SetWidth", function(self, w)
		rawset(self, "__width", w)
		return chain("SetWidth", self, w)
	end)
	set("SetHeight", function(self, h)
		rawset(self, "__height", h)
		return chain("SetHeight", self, h)
	end)
	set("SetSize", function(self, w, h)
		methods.SetWidth(self, w)
		methods.SetHeight(self, h)
	end)
	set("SetText", function(self, t) -- a font string's measured size moves its dependants
		rawset(self, "__text", t ~= nil and tostring(t) or nil)
		return chain("SetText", self, t)
	end)
	set("GetText", function(self)
		return rawget(self, "__text") or ""
	end)
	set("Show", function(self)
		rawset(self, "__shown", true)
		return chain("Show", self)
	end)
	set("Hide", function(self)
		rawset(self, "__shown", false)
		return chain("Hide", self)
	end)
	set("SetShown", function(self, on)
		return on and methods.Show(self) or methods.Hide(self)
	end)
	set("IsShown", function(self)
		return rawget(self, "__shown") ~= false
	end)
	set("IsVisible", function(self)
		local node = self
		while node do
			if rawget(node, "__shown") == false then
				return false
			end
			node = rawget(node, "__parent")
		end
		return true
	end)
	set("SetParent", function(self, p)
		rawset(self, "__parent", p)
		return chain("SetParent", self, p)
	end)
	set("EnableMouse", function(self, on)
		rawset(self, "__mouse", on and true or false)
	end)
	set("IsMouseEnabled", function(self)
		return rawget(self, "__mouse") == true
	end)
	-- scrolling and clipping: a ScrollFrame's scroll child (re-parented to it, as the client does) moves by the scroll
	-- offsets and is clipped to the scroll frame; SetClipsChildren(true) clips every child
	set("SetScrollChild", function(self, child)
		rawset(self, "__scrollChild", child)
		if child then
			rawset(child, "__parent", self)
		end
		dirty()
	end)
	set("GetScrollChild", function(self)
		return rawget(self, "__scrollChild")
	end)
	for _, k in ipairs({ { "Vertical", "scroll" }, { "Horizontal", "hscroll" } }) do
		set("Set" .. k[1] .. "Scroll", function(self, v)
			values(self)[k[2]] = v
			dirty()
		end)
		set("Get" .. k[1] .. "Scroll", function(self)
			return values(self)[k[2]] or 0
		end)
	end
	set("GetVerticalScrollRange", function(self)
		local child = rawget(self, "__scrollChild")
		if not child then
			return 0
		end
		return math.max(0, W.solved(child).height - W.solved(self).height)
	end)
	set("SetClipsChildren", function(self, on)
		rawset(self, "__clips", on and true or nil)
		dirty()
	end)
	set("DoesClipChildren", function(self)
		return rawget(self, "__clips") == true
	end)
	local function region(kind)
		return function(self, name, layer)
			local r = host.create(kind, type(name) == "string" and name or nil, self)
			rawset(r, "__kind", kind)
			rawset(r, "__layer", layer)
			return r
		end
	end
	set("CreateFontString", region("FontString"))
	set("CreateTexture", region("Texture"))

	-- the text area's measure sizes a font string with no explicit size; without it the solver estimates
	function pf.TextSize(object, width)
		if W.installed.text then
			local t = W.measure(object, width)
			return t.width, t.height
		end
	end
	-- the width a font string wraps at: two anchors' span, else its SetWidth (read by the text area's W.text)
	function W.textWidth(fs)
		local r = W.solved(fs)
		if r.wFromPoints and not r.failed then
			return r.width
		end
		return rawget(fs, "__w")
	end

	function W.scene()
		if not scene then
			for i, f in ipairs(host.frames) do -- a frame's kind is the CreateFrame type its stub was named for
				if not rawget(f, "__kind") then
					rawset(f, "__kind", rawget(f, "__stub"))
				end
				rawset(f, "__order", i)
			end
			scene = G.Solve({
				Frames = function()
					return host.frames
				end,
			}, pf, {
				lazy = true,
				root = host.root,
				lookup = host.lookup,
				rootWidth = host.rootWidth,
				rootHeight = rootH(),
			})
		end
		return scene
	end
	--- The solver's raw record for `object`: { left, top, width, height, widthKnown, heightKnown, placed, failed }.
	function W.solved(object)
		return W.scene().rectOf(object)
	end

	-- Spacing queries. One space: pixels, x right and y DOWN from the screen's top-left, so top < bottom and
	-- "next top minus previous bottom" is the gap between two stacked rows.

	--- { left, right, top, bottom, width, height } of `object` after the solve; an error when the object has no
	--- rectangle (unplaced, also through an unplaced relative; unsized on an axis; in an anchor cycle; anchored to the
	--- far edge of a relative with no size), so a spacing assert never reads a placeholder.
	function W.rect(object)
		local r = W.solved(object)
		local why = r.failed and (r.failed .. (r.via and (" via " .. r.via) or ""))
			or not (r.placed or r.root) and "unplaced"
			or not r.widthKnown and "no width"
			or not r.heightKnown and "no height"
			or r.unsure
		if why then
			error(("wowui: %s has no rectangle (%s)"):format((G.Describe(object, pf)), why), 2)
		end
		return {
			left = r.left,
			right = r.left + r.width,
			top = r.top,
			bottom = r.top + r.height,
			width = r.width,
			height = r.height,
		}
	end
	--- The part of `object` the client draws and hit-tests: its rect cut by every clipping ancestor (a ScrollFrame
	--- for whatever sits in its scroll child, a frame with SetClipsChildren(true) for all its children), in W.rect's
	--- space; nil when it is clipped away entirely. Errors as W.rect does.
	function W.visibleRect(object)
		local r = W.rect(object)
		local node, child = rawget(object, "__parent"), object
		while node do
			local clip = rawget(node, "__clips") or rawget(node, "__scrollChild") == child
			if clip and node ~= host.root then
				local c = W.rect(node)
				r.left, r.top = math.max(r.left, c.left), math.max(r.top, c.top)
				r.right, r.bottom = math.min(r.right, c.right), math.min(r.bottom, c.bottom)
				if r.right <= r.left or r.bottom <= r.top then
					return nil
				end
				r.width, r.height = r.right - r.left, r.bottom - r.top
			end
			node, child = rawget(node, "__parent"), node
		end
		return r
	end
	--- `child`'s distance inside `parent` (default: its parent) on each side: { left, right, top, bottom }, each
	--- positive inward. Padding: inset(child, card).left == the padding token.
	function W.inset(child, parent)
		local c, p = W.rect(child), W.rect(parent or rawget(child, "__parent"))
		return { left = c.left - p.left, right = p.right - c.right, top = c.top - p.top, bottom = p.bottom - c.bottom }
	end
	--- The space from `a` to the next sibling `b`: b.top - a.bottom (axis "y", the default) or b.left - a.right ("x").
	--- Negative when they overlap.
	function W.gap(a, b, axis)
		local ra, rb = W.rect(a), W.rect(b)
		if axis == "x" then
			return rb.left - ra.right
		end
		return rb.top - ra.bottom
	end

	--- Resizes `frame` through `sizes` and calls fn(size, i) after each step, then puts its own size back. A size is
	--- a width (number) or { w, h } (nil keeps that axis). Every resize drops the scene, so each call sees every
	--- descendant re-solved, and with the scripts area installed the OnSizeChanged settle and then one tick (the next
	--- frame's OnUpdate under `frame`, then a settle) run between the resize and fn (and after the size is put back).
	--- Build a drag with W.steps.
	function W.resizeSweep(frame, sizes, fn)
		local w0, h0 = rawget(frame, "__width"), rawget(frame, "__height")
		local function settle()
			if W.settle then
				W.settle()
				W.tick(nil, frame)
			end
		end
		local function restore()
			methods.SetWidth(frame, w0)
			methods.SetHeight(frame, h0)
			settle()
		end
		for i, size in ipairs(sizes) do
			local w, h = size, nil
			if type(size) == "table" then
				w, h = size[1], size[2]
			end
			if w then
				methods.SetWidth(frame, w)
			end
			if h then
				methods.SetHeight(frame, h)
			end
			settle()
			-- a sweep that cannot resize (the axis is sized by anchors) would pass every rule vacuously
			local r = W.solved(frame)
			local why = w and r.width ~= w and ("%s wide after SetWidth(%s): its width"):format(tostring(r.width), tostring(w))
				or h and r.height ~= h and ("%s tall after SetHeight(%s): its height"):format(tostring(r.height), tostring(h))
			if why then
				restore() -- the frame's own size back before the error, so a failing test leaves no swept size behind
				error(("wowui: %s is %s comes from anchors"):format((G.Describe(frame, pf)), why), 2)
			end
			fn(size, i)
		end
		restore()
	end
	--- The numbers from `a` to `b` (both included) in `step` px steps (default 1): a drag-like sequence.
	function W.steps(a, b, step)
		assert(step ~= 0, "wowui: steps needs a step other than 0")
		step = math.abs(step or 1) * (b < a and -1 or 1)
		local out = {}
		for v = a, b, step do
			out[#out + 1] = v
		end
		if out[#out] ~= b then
			out[#out + 1] = b
		end
		return out
	end

	local function read(name, object, ...)
		if o.onRead then
			o.onRead(name, object, ...)
		end
		return ...
	end
	-- the client's getters, y up from the bottom of the screen; an object with no anchor answers nil for its edges
	local function edges(self)
		local r = W.solved(self)
		if r.failed or not (r.placed or r.root) then -- the root is placed by definition
			return nil
		end
		local h = rootH()
		return r.left, r.left + r.width, h - r.top, h - r.top - r.height
	end
	set("GetLeft", function(self)
		return read("GetLeft", self, (edges(self)))
	end)
	set("GetRight", function(self)
		return read("GetRight", self, (select(2, edges(self))))
	end)
	set("GetTop", function(self)
		return read("GetTop", self, (select(3, edges(self))))
	end)
	set("GetBottom", function(self)
		return read("GetBottom", self, (select(4, edges(self))))
	end)
	set("GetWidth", function(self)
		local r = W.solved(self)
		return read("GetWidth", self, r.widthKnown and r.width or rawget(self, "__width") or 0)
	end)
	set("GetHeight", function(self)
		local r = W.solved(self)
		return read("GetHeight", self, r.heightKnown and r.height or rawget(self, "__height") or 0)
	end)
	set("GetSize", function(self)
		return methods.GetWidth(self), methods.GetHeight(self)
	end)
	set("GetRect", function(self)
		local l, _, _, b = edges(self)
		if not l then
			return read("GetRect", self, nil)
		end
		return read("GetRect", self, l, b, methods.GetWidth(self), methods.GetHeight(self))
	end)
	set("GetCenter", function(self)
		local l, r, t, b = edges(self)
		if not l then
			return read("GetCenter", self, nil)
		end
		return read("GetCenter", self, (l + r) / 2, (t + b) / 2)
	end)
	set("GetNumPoints", function(self)
		return #(rawget(self, "__points") or {})
	end)
	set("GetPoint", function(self, i)
		local p = (rawget(self, "__points") or {})[i or 1]
		if not p then
			return nil
		end
		local n = G.NormalizePoint(p[1], p[2], p[3], p[4], p[5])
		return n.point, n.relativeTo, n.relativePoint, n.x, n.y
	end)
end

return M
