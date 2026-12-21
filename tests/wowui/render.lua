-- tests/wowui/render.lua: COPIED from tbc-new addon/test/ui_preview_render.lua (MIT, zmsl) for the wowui POC; edits
-- are marked "wowui". The TGA->PNG section is left out. Original header follows.
-- addon/test/ui_preview_render.lua: the anchor solver and the static-HTML renderer behind
-- addon/test/ui_preview.lua. UI-DESIGN.md §7 -- test-side tooling only; nothing here is
-- shipped in the addon and nothing under addon/WowSimsTBC/ knows it exists.
--
--   local R = dofile("addon/test/ui_preview_render.lua")
--   local scene = R.Solve(H, PF)                 -- every fake frame -> an absolute rectangle
--   local html  = R.Render(scene, { root = win.frame, width = 820, height = 560 })
--
-- THE SOLVER (R.Solve). WoW's layout is a constraint system, not a box model: an object has a
-- list of SetPoint(point, relativeTo, relativePoint, x, y) tuples, and its rectangle is whatever
-- satisfies them. One point plus a size places it; two points on opposite edges DEFINE the size
-- and any SetWidth/SetHeight is ignored on that axis. The game's coordinate space is
-- bottom-left origin with y going UP; everything below is converted once, at the point a
-- constraint is read, into a TOP-LEFT origin pixel space with y going DOWN (`y` negated), which
-- is what CSS wants and what makes the output comparable with the desktop screenshots.
--
-- Defaults it models, because the toolkit relies on them:
--   * relativeTo omitted    -> the object's parent (a region's parent is the frame that made it)
--   * relativePoint omitted -> the same point as the object's own
--   * SetAllPoints(rel)     -> TOPLEFT/TOPLEFT and BOTTOMRIGHT/BOTTOMRIGHT against rel
--   * a ScrollFrame's scroll child with no points of its own -> the scroll frame's TOPLEFT,
--     lifted by SetVerticalScroll's offset (W.ScrollArea's content frame is exactly this)
--
-- What it does not pretend about: an object with no points at all and no scroll-child parent is
-- UNPLACED -- the client would give it no rectangle and draw nothing. It is reported by name,
-- tagged `data-unplaced="1"` and outlined in magenta in the page, and laid out at its parent's
-- top-left so the subtree under it is still reviewable; `strict` leaves it out entirely, which
-- is what the client would show. An object with one point on an axis and no size on it is
-- UNSIZED: a font string in that state is left to the browser (see the fidelity notes), a frame
-- or texture is reported.
--
-- DRAW ORDER. Frame strata first (BACKGROUND < LOW < MEDIUM < HIGH < DIALOG < FULLSCREEN <
-- FULLSCREEN_DIALOG < TOOLTIP), then the top-level WINDOW BAND (see below), then frame level,
-- then creation order; within one frame its regions go by draw layer (BACKGROUND < BORDER <
-- ARTWORK < OVERLAY < HIGHLIGHT), then the sublevel CreateTexture was given, then creation
-- order. Both strata and level are INHERITED from the parent when the object never set one,
-- exactly as the client does it.

local R = {}

local floor = math.floor
local abs = math.abs
local max = math.max
local min = math.min
local format = string.format
local concat = table.concat
local insert = table.insert
local rawget = rawget
local sort = table.sort

------------------------------------------------------------------------------------------
-- Constants
------------------------------------------------------------------------------------------

R.STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
R.LAYERS = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }

-- Anchor fractions in the TOP-LEFT origin space: ax across, ay down.
R.ANCHORS = {
	TOPLEFT = { 0, 0 }, TOP = { 0.5, 0 }, TOPRIGHT = { 1, 0 },
	LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 }, RIGHT = { 1, 0.5 },
	BOTTOMLEFT = { 0, 1 }, BOTTOM = { 0.5, 1 }, BOTTOMRIGHT = { 1, 1 },
}

local DEFAULT_STRATA = "MEDIUM"
local DEFAULT_LAYER = "ARTWORK"

-- What a frame built from one of the client's XML templates is drawn at when the template is
-- the only thing that would have given it a size. 32 is UIPanelCloseButton's, the one the
-- toolkit actually uses (ui/widgets.lua's W.Window and W.TextPopup).
local TEMPLATE_SIZE = 32

-- Text metrics. A font string that was never given a SetWidth/SetHeight is sized by the GAME
-- from its text, and everything anchored to its BOTTOM or its RIGHT depends on that size -- the
-- window subtitle under the title, the tab bar's badge after its label. There is no font engine
-- here, so the solver estimates: an average advance of 0.52 em (measured across Plus Jakarta
-- Sans's ASCII range) and a 1.25 line box. The estimate is used ONLY to resolve the anchors of
-- other objects and to give the box a height; the string itself is still laid out by the browser
-- and is allowed to spill its estimated box, so what a reviewer reads is the browser's truth and
-- never a number invented here. Expect a few per cent of horizontal error on a long run of text,
-- and more on anything non-ASCII (the estimate counts bytes).
local AVG_ADVANCE = 0.52
local LINE_HEIGHT = 1.25

------------------------------------------------------------------------------------------
-- Point normalisation
------------------------------------------------------------------------------------------

-- The four SetPoint shapes the client accepts, reduced to one record. `relativeTo` stays
-- whatever was passed (an object, a global frame name, or nil meaning "my parent").
function R.NormalizePoint(point, a2, a3, a4, a5)
	if a2 == nil then
		return { point = point, relativeTo = nil, relativePoint = point, x = 0, y = 0 }
	end
	if type(a2) == "number" then
		return { point = point, relativeTo = nil, relativePoint = point, x = a2, y = a3 or 0 }
	end
	return { point = point, relativeTo = a2, relativePoint = a3 or point, x = a4 or 0, y = a5 or 0 }
end

local function normalizedPoints(object, PF)
	local out = {}
	local points = rawget(object, "__points")
	for i = 1, #(points or {}) do
		local p = points[i]
		out[#out + 1] = R.NormalizePoint(p[1], p[2], p[3], p[4], p[5])
	end
	if #out == 0 then
		local all = PF and PF.AllPoints(object)
		if all ~= nil then
			local rel = all ~= true and all or nil
			out[1] = { point = "TOPLEFT", relativeTo = rel, relativePoint = "TOPLEFT", x = 0, y = 0 }
			out[2] = { point = "BOTTOMRIGHT", relativeTo = rel, relativePoint = "BOTTOMRIGHT", x = 0, y = 0 }
		end
	end
	return out
end

------------------------------------------------------------------------------------------
-- One axis of the constraint system
------------------------------------------------------------------------------------------

-- cons = { { a = anchorFraction, t = target }, ... }; `explicit` is SetWidth/SetHeight.
--
-- The client's rule, and the reason this is not a least-squares fit: only two OPPOSING EDGE
-- anchors define a size. LEFT+RIGHT gives a width and TOP+BOTTOM gives a height; every other
-- combination keeps SetWidth/SetHeight and positions the object from the edge anchor it does
-- have (a middle anchor -- LEFT/RIGHT/CENTER vertically, TOP/BOTTOM/CENTER horizontally --
-- only ever positions). That is what makes the ubiquitous idiom
--
--   f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)  f:SetPoint("RIGHT", parent, "RIGHT")
--   f:SetHeight(20)
--
-- a 20-tall bar rather than a frame half the parent's height, and it is exactly how
-- ui/widgets.lua's W.TabBar and every table row is built.
--
-- Returns: known = the size is settled, start/size the rectangle on that axis;
-- anchorFrac/anchorTarget the one constraint it does have when the size is not.
local function solveAxis(cons, explicit)
	if #cons == 0 then
		return { known = false, placed = false }
	end
	local lo, hi, mid
	for i = 1, #cons do
		local c = cons[i]
		if c.a <= 1e-9 then
			lo = lo or c
		elseif c.a >= 1 - 1e-9 then
			hi = hi or c
		else
			mid = mid or c
		end
	end
	if lo ~= nil and hi ~= nil then
		return { known = true, placed = true, start = lo.t, size = hi.t - lo.t, fromPoints = true }
	end
	local c = lo or hi or mid or cons[1]
	if explicit ~= nil and explicit > 0 then
		return { known = true, placed = true, start = c.t - c.a * explicit, size = explicit }
	end
	return { known = false, placed = true, anchorFrac = c.a, anchorTarget = c.t }
end
R.SolveAxis = solveAxis

------------------------------------------------------------------------------------------
-- The scene
------------------------------------------------------------------------------------------

-- The size the game would give a font string, estimated. `width` is a SetWidth if there was one,
-- which is what decides how many lines a wrapping label takes.
local function estimateText(object, width, PF)
	local font = rawget(object, "__font")
	local size = (font and font.size) or 10
	local text = tostring(rawget(object, "__text") or "")
	local longest, lines = 0, 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		longest = max(longest, #line)
		lines = lines + 1
	end
	lines = max(1, lines - (text:sub(-1) == "\n" and 0 or 0))
	local textWidth = longest * size * AVG_ADVANCE
	if width ~= nil and width > 0 and (PF == nil or PF.WordWrap(object) ~= false) then
		lines = max(lines, math.ceil(textWidth / max(1, width)))
	end
	return textWidth, lines * size * LINE_HEIGHT
end
R.EstimateText = estimateText

local function objectName(object)
	local name = rawget(object, "__name")
	if name ~= nil then
		return tostring(name)
	end
	return nil
end

local function describe(object, PF)
	local kind = rawget(object, "__kind") or "?"
	local name = objectName(object)
	local widget = PF and PF.WidgetKind(object)
	local site, owner = nil, nil
	if PF then
		site, owner = PF.Site(object)
	end
	local label = name or widget or kind
	if owner then
		label = label .. " @ " .. owner
	elseif site then
		label = label .. " @ " .. site
	end
	return label, kind, name, widget, site, owner
end
R.Describe = describe

-- Every fake object the harness has made, frames in creation order with each frame's regions
-- right behind it.
local function enumerate(H)
	local frames, out = H.Frames(), {}
	for i = 1, #frames do
		local frame = frames[i]
		out[#out + 1] = frame
		local regions = rawget(frame, "__regions") or {}
		for r = 1, #regions do
			out[#out + 1] = regions[r]
		end
	end
	return out
end
R.Enumerate = enumerate

-- R.Solve(H, PF, opts) -> scene
--   scene.rect[object]    = { left, top, width, height, widthKnown, heightKnown }
--   scene.visible[object] = true when the object and every ancestor is shown
--   scene.alpha[object]   = the inherited alpha product
--   scene.unplaced        = { { object, label }, ... } -- no anchors at all
--   scene.unsized         = { { object, label, axis }, ... }
function R.Solve(H, PF, opts)
	opts = opts or {}
	local objects = enumerate(H)
	local scene = {
		H = H, PF = PF, objects = objects,
		rect = {}, visible = {}, alpha = {}, strata = {}, level = {}, band = {},
		unplaced = {}, unsized = {}, cyclic = {},
	}

	local root = opts.root or (H.mock and H.mock.UIParent)
	local rootWidth = opts.rootWidth or (root and rawget(root, "__width")) or 1024
	local rootHeight = opts.rootHeight or (root and rawget(root, "__height")) or 768

	local state = {} -- nil | "working" | "done"

	local function parentOf(object)
		return rawget(object, "__parent")
	end

	local function resolveRelative(object, rel)
		if rel == nil then
			return parentOf(object)
		end
		if type(rel) == "string" then
			return (opts.lookup or _G)[rel] -- wowui: the addon's private env
		end
		return rel
	end

	local rectOf -- forward

	-- The scroll-child default: a frame handed to SetScrollChild with no points of its own sits
	-- at its scroll frame's TOPLEFT, lifted by the current SetVerticalScroll offset -- and, for
	-- a HORIZONTAL scroll frame (track HR, ui/widgets.lua's W.ScrollArea horizontal mode), moved
	-- left by SetHorizontalScroll's. Both can be set on the same frame; whichever is 0 leaves
	-- that axis where it always was.
	local function scrollChildPoints(object)
		local parent = parentOf(object)
		if parent == nil or rawget(parent, "__scrollChild") ~= object then
			return nil
		end
		local values = rawget(parent, "__values") or {}
		return { { point = "TOPLEFT", relativeTo = parent, relativePoint = "TOPLEFT",
			x = -(values.hscroll or 0), y = values.scroll or 0 } }
	end

	rectOf = function(object)
		local cached = scene.rect[object]
		if cached ~= nil then
			return cached
		end
		if object == root then
			local rect = { left = 0, top = 0, width = rootWidth, height = rootHeight, widthKnown = true, heightKnown = true, root = true }
			scene.rect[object] = rect
			state[object] = "done"
			return rect
		end
		if state[object] == "working" then
			insert(scene.cyclic, { object = object, label = (describe(object, PF)) })
			local rect = { left = 0, top = 0, width = 0, height = 0, widthKnown = false, heightKnown = false, failed = "cycle" }
			scene.rect[object] = rect
			return rect
		end
		state[object] = "working"

		local points = normalizedPoints(object, PF)
		if #points == 0 then
			points = scrollChildPoints(object) or points
		end

		local explicitW = rawget(object, "__width")
		local explicitH = rawget(object, "__height")

		if #points == 0 then
			-- UNPLACED. The client would draw nothing at all (a frame with no anchor has no
			-- rectangle), which would make a preview of a tab whose root widget forgot its
			-- SetPoint an empty page and tell a reviewer nothing. So it is laid out at its
			-- parent's top-left, flagged in the DOM (data-unplaced), outlined in the page and
			-- listed in the run's report -- and `strict` drops it instead.
			insert(scene.unplaced, { object = object, label = (describe(object, PF)) })
			local parent = parentOf(object)
			local base = parent ~= nil and rectOf(parent) or { left = 0, top = 0 }
			local rect = {
				left = base.left, top = base.top,
				width = (explicitW and explicitW > 0) and explicitW or 0,
				height = (explicitH and explicitH > 0) and explicitH or 0,
				widthKnown = explicitW ~= nil and explicitW > 0, heightKnown = explicitH ~= nil and explicitH > 0,
				failed = "unplaced",
			}
			scene.rect[object] = rect
			state[object] = "done"
			return rect
		end

		local hCons, vCons = {}, {}
		for i = 1, #points do
			local p = points[i]
			local anchor = R.ANCHORS[tostring(p.point):upper()]
			local relAnchor = R.ANCHORS[tostring(p.relativePoint):upper()]
			local rel = resolveRelative(object, p.relativeTo)
			if anchor ~= nil and relAnchor ~= nil and rel ~= nil then
				local relRect = rectOf(rel)
				-- x moves right, y moves UP in the game; this space has y going down.
				insert(hCons, { a = anchor[1], t = relRect.left + relAnchor[1] * relRect.width + p.x })
				insert(vCons, { a = anchor[2], t = relRect.top + relAnchor[2] * relRect.height - p.y })
			end
		end

		-- A font string with no SetWidth/SetHeight still has a size in the client; estimate it.
		local useW, useH = explicitW, explicitH
		local wEstimated, hEstimated = false, false
		if rawget(object, "__kind") == "FontString" then
			local estW, estH -- wowui: the host's own text metrics first (Hekili's H.FontMetrics)
			if PF and PF.TextSize then
				estW, estH = PF.TextSize(object, explicitW)
			end
			if estW == nil then
				estW, estH = estimateText(object, explicitW, PF)
			end
			if useW == nil or useW <= 0 then
				useW, wEstimated = estW, true
			end
			if useH == nil or useH <= 0 then
				useH, hEstimated = estH, true
			end
		end

		local h = solveAxis(hCons, useW)
		local v = solveAxis(vCons, useH)

		local rect = {
			wEstimated = (wEstimated and h.known and not h.fromPoints) or nil,
			hEstimated = (hEstimated and v.known and not v.fromPoints) or nil,
			left = h.known and h.start or (h.placed and h.anchorTarget) or 0,
			top = v.known and v.start or (v.placed and v.anchorTarget) or 0,
			width = h.known and h.size or 0,
			height = v.known and v.size or 0,
			widthKnown = h.known, heightKnown = v.known,
			hAnchor = h.anchorFrac, vAnchor = v.anchorFrac,
			placed = h.placed or v.placed,
		}
		if not h.placed and not v.placed then
			rect.failed = "unplaced"
			insert(scene.unplaced, { object = object, label = (describe(object, PF)) })
		end
		scene.rect[object] = rect
		state[object] = "done"
		return rect
	end

	-- wowui live mode: the rect of one object on demand (anchors resolved lazily, cached for this scene only); the
	-- caller drops the scene on any recorded mutation.
	scene.rectOf = rectOf
	if opts.lazy then
		return scene
	end

	-- Visibility and alpha inherit down the parent chain; a region is hidden with its frame.
	local visState = {}
	local function visibleOf(object)
		local cached = visState[object]
		if cached ~= nil then
			return cached[1], cached[2]
		end
		local shown = rawget(object, "__shown") ~= false
		local alpha = rawget(object, "__alpha")
		alpha = (type(alpha) == "number") and alpha or 1
		local parent = parentOf(object)
		if parent ~= nil and parent ~= object then
			local pShown, pAlpha = visibleOf(parent)
			shown = shown and pShown
			alpha = alpha * pAlpha
		end
		visState[object] = { shown, alpha }
		return shown, alpha
	end

	-- Strata and level inherit too.
	-- Which top-level window an object belongs to. The client assigns a new frame the level
	-- parent+1, so two windows parented to UIParent both start at 2 and a deep label in the one
	-- built first would out-draw the second one's backdrop. Real windows do not behave that way
	-- (they are raised as a unit), so a whole top-level subtree is ordered as a BAND, by the
	-- creation order of the window that roots it, and levels only order things inside one band.
	-- This is the preview's one deliberate departure from a literal reading of the draw rules;
	-- it is what makes the quick-sim panel and the text popup read as separate windows.
	local bandState = {}
	local function bandOf(object)
		local cached = bandState[object]
		if cached ~= nil then
			return cached
		end
		local parent = parentOf(object)
		local band
		if parent == nil or parent == root or parent == object then
			band = PF and PF.Order(object) or 0
		else
			band = bandOf(parent)
		end
		bandState[object] = band
		return band
	end

	local strataState, levelState = {}, {}
	local function strataOf(object)
		local cached = strataState[object]
		if cached ~= nil then
			return cached
		end
		local own = PF and PF.Strata(object)
		if own == nil then
			local parent = parentOf(object)
			own = (parent ~= nil and parent ~= object) and strataOf(parent) or DEFAULT_STRATA
		end
		own = tostring(own):upper()
		if R.STRATA[own] == nil then
			own = DEFAULT_STRATA
		end
		strataState[object] = own
		return own
	end
	local function levelOf(object)
		local cached = levelState[object]
		if cached ~= nil then
			return cached
		end
		local own = PF and PF.Level(object)
		if own == nil then
			local parent = parentOf(object)
			own = (parent ~= nil and parent ~= object) and (levelOf(parent) + 1) or 1
		end
		levelState[object] = own
		return own
	end

	for i = 1, #objects do
		local object = objects[i]
		rectOf(object)
		local shown, alpha = visibleOf(object)
		scene.visible[object] = shown
		scene.alpha[object] = alpha
		local kind = rawget(object, "__kind")
		local host = (kind == "Texture" or kind == "FontString") and (parentOf(object) or object) or object
		scene.strata[object] = strataOf(host)
		scene.level[object] = levelOf(host)
		scene.band[object] = bandOf(host)
		local rect = scene.rect[object]
		if rect.failed == nil and (not rect.widthKnown or not rect.heightKnown) then
			insert(scene.unsized, {
				object = object, label = (describe(object, PF)),
				axis = (not rect.widthKnown and not rect.heightKnown) and "both" or (not rect.widthKnown and "width" or "height"),
			})
		end
	end

	return scene
end

------------------------------------------------------------------------------------------
-- Draw order
------------------------------------------------------------------------------------------

-- One sortable key per object. A frame draws under its own regions and under any child frame
-- whose level is higher, which is the client's own rule.
function R.Order(scene, object)
	local PF = scene.PF
	local kind = rawget(object, "__kind")
	local isRegion = kind == "Texture" or kind == "FontString"
	local host = isRegion and (rawget(object, "__parent") or object) or object
	local strata = R.STRATA[scene.strata[object]] or R.STRATA[DEFAULT_STRATA]
	local band = scene.band[object] or 0
	local level = scene.level[object] or 1
	local layer = isRegion and (R.LAYERS[tostring(rawget(object, "__layer") or DEFAULT_LAYER):upper()] or R.LAYERS[DEFAULT_LAYER]) or 0
	local sublevel = isRegion and (PF and PF.Sublevel(object) or 0) or 0
	local order = PF and PF.Order(object) or 0
	local hostOrder = PF and PF.Order(host) or 0
	return { strata, band, level, hostOrder, layer, sublevel, order }
end

local function lessKey(a, b)
	for i = 1, 7 do
		if a[i] ~= b[i] then
			return a[i] < b[i]
		end
	end
	return false
end

-- Every visible object with a usable rectangle, back to front. `strict` leaves out the
-- anchorless ones, which is what the client itself would draw.
function R.Draw(scene, opts)
	opts = opts or {}
	local out = {}
	for i = 1, #scene.objects do
		local object = scene.objects[i]
		local rect = scene.rect[object]
		if scene.visible[object] and rect.failed ~= "cycle" and (not opts.strict or rect.failed ~= "unplaced") then
			out[#out + 1] = { object = object, key = R.Order(scene, object), seq = i }
		end
	end
	sort(out, function(a, b)
		if lessKey(a.key, b.key) then
			return true
		end
		if lessKey(b.key, a.key) then
			return false
		end
		return a.seq < b.seq
	end)
	return out
end

local ESCAPES = { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;", ['"'] = "&quot;", ["'"] = "&#39;" }

-- wowui: the client's escape codes as a reader sees them (colour/link codes dropped, an inline texture a square)
function R.Plain(t)
	t = tostring(t):gsub("|[TA].-|[ta]", "\226\150\160"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	return (t:gsub("|H.-|h", ""):gsub("|h", ""):gsub("|[Ww]", ""))
end

local function esc(text)
	return (tostring(text == nil and "" or text):gsub("[&<>\"']", ESCAPES))
end
R.Escape = esc

local function num(value)
	value = value or 0
	if value ~= value then -- NaN
		return "0"
	end
	local rounded = floor(value * 100 + 0.5) / 100
	if rounded == floor(rounded) then
		return format("%d", rounded)
	end
	return (format("%.2f", rounded):gsub("0+$", ""):gsub("%.$", ""))
end
R.Num = num

local function rgba(color, alpha)
	if color == nil then
		return nil
	end
	local a = (color[4] == nil and 1 or color[4]) * (alpha or 1)
	return format("rgba(%d,%d,%d,%s)", floor((color[1] or 0) * 255 + 0.5), floor((color[2] or 0) * 255 + 0.5), floor((color[3] or 0) * 255 + 0.5), num(a))
end
R.Rgba = rgba

-- "Interface\AddOns\WowSimsTBC\media\bg\warrior_dps.tga" -> the file under the addon, or nil
-- for a path the client owns (Interface\Icons\..., Interface\Buttons\..., ...).
function R.AddonTexturePath(texture)
	if type(texture) ~= "string" then
		return nil
	end
	local rel = texture:gsub("\\", "/")
	local media = rel:match("[Ii]nterface/[Aa]dd[Oo]ns/WowSimsTBC/(.+)$")
	return media
end

local FONT_FACES = {
	["PlusJakartaSans-Regular.ttf"] = { family = "WowSimsPreview", weight = 400 },
	["PlusJakartaSans-Bold.ttf"] = { family = "WowSimsPreview", weight = 700 },
}

local function fontFor(object, PF)
	local font = rawget(object, "__font")
	local path = font and font.path
	local size = (font and font.size) or 10
	local flags = (font and font.flags) or ""
	local file = type(path) == "string" and path:gsub("\\", "/"):match("([^/]+)$") or nil
	local face = file and FONT_FACES[file]
	if face ~= nil then
		return "WowSimsPreview", face.weight, size, flags, file
	end
	-- The §3.2 fallback: the game font. There is no Friz Quadrata here, so say so with a stack
	-- that is obviously not the shipped face rather than pretending.
	return "Georgia, 'Times New Roman', serif", 400, size, flags, file
end

local JUSTIFY_H = { LEFT = "left", CENTER = "center", RIGHT = "right" }
local JUSTIFY_V = { TOP = "flex-start", MIDDLE = "center", BOTTOM = "flex-end" }

-- The nearest ScrollFrame above an object, whose rectangle clips it.
local function clipperOf(scene, object)
	local node = rawget(object, "__parent")
	while node ~= nil do
		if rawget(node, "__kind") == "ScrollFrame" then
			return node
		end
		node = rawget(node, "__parent")
	end
	return nil
end

local function styleOf(pieces)
	return concat(pieces, ";")
end

-- R.Render(scene, opts) -> html, report
--   opts.root        the frame whose top-left is the canvas origin (default: UIParent)
--   opts.width/.height  the canvas, in game units (== CSS px at 1:1)
--   opts.title, opts.outline, opts.fontDir, opts.imageDir, opts.images
function R.Render(scene, opts)
	opts = opts or {}
	local PF = scene.PF
	local root = opts.root
	local rootRect = root and scene.rect[root] or { left = 0, top = 0, width = 1024, height = 768 }
	local ox, oy = rootRect.left, rootRect.top
	local canvasW = opts.width or rootRect.width
	local canvasH = opts.height or rootRect.height

	local drawn = R.Draw(scene, { strict = opts.strict })
	local body, report = {}, {
		elements = 0, textures = 0, fontStrings = 0, frames = 0,
		offCanvas = 0, placeholders = {}, images = {}, unsizedDrawn = 0, templated = {}, estimatedText = 0,
	}

	for index = 1, #drawn do
		local entry = drawn[index]
		local object = entry.object
		local rect0 = scene.rect[object]
		local rect = rect0
		local kind = rawget(object, "__kind")
		local alpha = scene.alpha[object] or 1
		local label, _, name, widget, site, owner = describe(object, PF)

		local isRegion = kind == "Texture" or kind == "FontString"
		local template = rawget(object, "__template")
		local widthKnown, heightKnown = rect.widthKnown, rect.heightKnown
		local width, height = rect.width, rect.height
		local templated = false

		-- A frame built from one of the client's XML templates ("UIPanelCloseButton") has no
		-- size headless: the template is what carries it. Draw it at the client's nominal size
		-- with the template's name on it rather than dropping a zero-sized box.
		if template ~= nil and not isRegion and (not widthKnown or not heightKnown) then
			templated = true
			if not widthKnown then
				width, widthKnown = TEMPLATE_SIZE, true
			end
			if not heightKnown then
				height, heightKnown = TEMPLATE_SIZE, true
			end
			report.templated[tostring(template)] = (report.templated[tostring(template)] or 0) + 1
		end

		-- rect.left/top hold the ANCHOR TARGET rather than the edge when the size is unknown,
		-- so a size supplied above has to be taken back off it.
		local left = (rect.widthKnown or not widthKnown) and rect.left or (rect.left - (rect.hAnchor or 0) * width)
		local top = (rect.heightKnown or not heightKnown) and rect.top or (rect.top - (rect.vAnchor or 0) * height)
		left = left - ox
		top = top - oy
		local pieces = { "z-index:" .. index }
		local classes = { "el", "k-" .. tostring(kind) }
		if rect0.failed == "unplaced" then
			classes[#classes + 1] = "up"
		end

		-- Horizontal placement: a known width is a plain left/width; an unknown one is anchored
		-- by the single constraint it does have and left to the browser.
		if widthKnown then
			pieces[#pieces + 1] = "left:" .. num(left) .. "px"
			pieces[#pieces + 1] = "width:" .. num(max(0, width)) .. "px"
		else
			local frac = rect.hAnchor or 0
			if frac >= 0.99 then
				pieces[#pieces + 1] = "right:" .. num(canvasW - left) .. "px"
			elseif frac >= 0.49 then
				pieces[#pieces + 1] = "left:" .. num(left) .. "px"
				classes[#classes + 1] = "cx"
			else
				pieces[#pieces + 1] = "left:" .. num(left) .. "px"
			end
		end
		if heightKnown then
			pieces[#pieces + 1] = "top:" .. num(top) .. "px"
			pieces[#pieces + 1] = "height:" .. num(max(0, height)) .. "px"
		else
			local frac = rect.vAnchor or 0
			if frac >= 0.99 then
				pieces[#pieces + 1] = "bottom:" .. num(canvasH - top) .. "px"
			elseif frac >= 0.49 then
				pieces[#pieces + 1] = "top:" .. num(top) .. "px"
				classes[#classes + 1] = "cy"
			else
				pieces[#pieces + 1] = "top:" .. num(top) .. "px"
			end
		end
		if not widthKnown or not heightKnown then
			report.unsizedDrawn = report.unsizedDrawn + 1
		end
		rect = { left = left + ox, top = top + oy, width = width, height = height,
			widthKnown = widthKnown, heightKnown = heightKnown }

		-- Clipping: only a ScrollFrame clips in this toolkit, and it clips to its own rectangle.
		local clipper = clipperOf(scene, object)
		if clipper ~= nil and rect.widthKnown and rect.heightKnown then
			local c = scene.rect[clipper]
			local t = max(0, c.top - rect.top)
			local l = max(0, c.left - rect.left)
			local b = max(0, (rect.top + rect.height) - (c.top + c.height))
			local r = max(0, (rect.left + rect.width) - (c.left + c.width))
			if t + l + b + r > 0.01 then
				pieces[#pieces + 1] = format("clip-path:inset(%spx %spx %spx %spx)", num(t), num(r), num(b), num(l))
			end
		end

		local inner = ""
		if kind == "FontString" then
			report.fontStrings = report.fontStrings + 1
			local family, weight, size, flags = fontFor(object, PF)
			local color = PF and PF.TextColor(object) or nil
			pieces[#pieces + 1] = "font-family:" .. family
			pieces[#pieces + 1] = "font-size:" .. num(size) .. "px"
			pieces[#pieces + 1] = "font-weight:" .. weight
			pieces[#pieces + 1] = "line-height:" .. num(size * 1.25) .. "px"
			pieces[#pieces + 1] = "color:" .. (rgba(color, alpha) or rgba({ 1, 1, 1, 1 }, alpha))
			local justifyH = (PF and PF.JustifyH(object)) or "LEFT"
			pieces[#pieces + 1] = "text-align:" .. (JUSTIFY_H[tostring(justifyH):upper()] or "left")
			local justifyV = (PF and PF.JustifyV(object)) or nil
			if justifyV ~= nil then
				pieces[#pieces + 1] = "display:flex"
				pieces[#pieces + 1] = "flex-direction:column"
				pieces[#pieces + 1] = "justify-content:" .. (JUSTIFY_V[tostring(justifyV):upper()] or "flex-start")
			end
			local wrap = PF and PF.WordWrap(object)
			if rect0.wEstimated then
				-- The box is the solver's estimate; the text is the browser's. Let it spill
				-- rather than hide the difference.
				pieces[#pieces + 1] = "white-space:nowrap"
				pieces[#pieces + 1] = "overflow:visible"
				report.estimatedText = report.estimatedText + 1
			elseif wrap == false or not widthKnown then
				pieces[#pieces + 1] = "white-space:nowrap"
				pieces[#pieces + 1] = "overflow:hidden"
			else
				pieces[#pieces + 1] = "white-space:pre-wrap"
			end
			if tostring(flags):find("OUTLINE", 1, true) then
				pieces[#pieces + 1] = "text-shadow:0 0 1px #000,0 0 2px #000"
			end
			inner = esc(R.Plain(rawget(object, "__text") or ""))
		elseif kind == "Texture" then
			report.textures = report.textures + 1
			local fill = PF and PF.ColorTexture(object) or nil
			local tint = PF and PF.VertexColor(object) or nil
			local texture = rawget(object, "__texture")
			local media = R.AddonTexturePath(texture)
			if media ~= nil and opts.images ~= nil and opts.images[media] ~= nil then
				pieces[#pieces + 1] = "background-image:url('" .. esc(opts.images[media]) .. "')"
				pieces[#pieces + 1] = "background-repeat:no-repeat"
				local l, r, t, b = PF and PF.TexCoord(object)
				if l ~= nil and (r - l) > 0 and (b - t) > 0 then
					pieces[#pieces + 1] = format("background-size:%s%% %s%%", num(100 / (r - l)), num(100 / (b - t)))
					local px = (abs(1 - (r - l)) < 1e-6) and 0 or (l / (1 - (r - l)) * 100)
					local py = (abs(1 - (b - t)) < 1e-6) and 0 or (t / (1 - (b - t)) * 100)
					pieces[#pieces + 1] = format("background-position:%s%% %s%%", num(px), num(py))
				else
					pieces[#pieces + 1] = "background-size:100% 100%"
				end
				if tint ~= nil then
					pieces[#pieces + 1] = "box-shadow:inset 0 0 0 9999px " .. rgba(tint, 0.35)
				end
				report.images[media] = (report.images[media] or 0) + 1
			elseif type(texture) == "string" and texture ~= "" then
				-- A client-owned path: a labelled placeholder, never an invented picture.
				classes[#classes + 1] = "ph"
				pieces[#pieces + 1] = "--ph:" .. (rgba(tint, alpha) or "rgba(140,150,170,.55)")
				inner = '<span class="phl">' .. esc((texture:gsub("\\", "/"):match("([^/]+)$")) or texture) .. "</span>"
				report.placeholders[texture] = (report.placeholders[texture] or 0) + 1
			else
				local color = fill or tint
				if color ~= nil then
					pieces[#pieces + 1] = "background:" .. rgba(color, alpha)
				end
			end
			if PF and PF.Desaturated(object) then
				pieces[#pieces + 1] = "filter:grayscale(1)"
			end
		else
			report.frames = report.frames + 1
			classes[#classes + 1] = "fr"
			local backdrop = PF and PF.Backdrop(object)
			if backdrop ~= nil and backdrop.color ~= nil then
				pieces[#pieces + 1] = "background:" .. rgba(backdrop.color, alpha)
			end
			if templated then
				classes[#classes + 1] = "ph"
				pieces[#pieces + 1] = "--ph:rgba(200,170,90,.55)"
				inner = '<span class="phl">' .. esc(tostring(template)) .. "</span>"
			end
			-- An EditBox draws its own text: the client has no font string for it, so the frame
			-- itself carries the SetFont/SetTextColor/SetJustifyH/SetTextInsets the box was given.
			if kind == "EditBox" then
				local family, weight, size = fontFor(object, PF)
				local left, right, top = PF and PF.TextInsets(object)
				pieces[#pieces + 1] = "font-family:" .. family
				pieces[#pieces + 1] = "font-size:" .. num(size) .. "px"
				pieces[#pieces + 1] = "font-weight:" .. weight
				pieces[#pieces + 1] = "line-height:" .. num(size * 1.25) .. "px"
				pieces[#pieces + 1] = "color:" .. ((PF and rgba(PF.TextColor(object), alpha)) or rgba({ 1, 1, 1, 1 }, alpha))
				pieces[#pieces + 1] = "text-align:" .. (JUSTIFY_H[tostring((PF and PF.JustifyH(object)) or "LEFT"):upper()] or "left")
				pieces[#pieces + 1] = format("padding:%spx %spx 0 %spx", num(top or 0), num(right or 0), num(left or 0))
				local multi = PF and PF.LastCall(object, "SetMultiLine")
				if multi ~= nil and multi[1] ~= false then
					pieces[#pieces + 1] = "white-space:pre-wrap"
					pieces[#pieces + 1] = "word-break:break-all"
					pieces[#pieces + 1] = "overflow:hidden"
				else
					pieces[#pieces + 1] = "white-space:nowrap"
					pieces[#pieces + 1] = "overflow:hidden"
				end
				inner = esc(R.Plain(rawget(object, "__text") or ""))
			end
			if alpha < 1 then
				pieces[#pieces + 1] = "opacity:" .. num(alpha)
			end
		end

		if rect.left - ox > canvasW or rect.top - oy > canvasH or (rect.left - ox + rect.width) < 0 or (rect.top - oy + rect.height) < 0 then
			report.offCanvas = report.offCanvas + 1
		end

		local attrs = {
			'class="' .. concat(classes, " ") .. '"',
			'style="' .. styleOf(pieces) .. '"',
			'data-type="' .. esc(kind) .. '"',
		}
		if name then
			attrs[#attrs + 1] = 'data-name="' .. esc(name) .. '"'
		end
		if widget then
			attrs[#attrs + 1] = 'data-widget="' .. esc(widget) .. '"'
		end
		if site then
			attrs[#attrs + 1] = 'data-site="' .. esc(site) .. '"'
		end
		if owner then
			attrs[#attrs + 1] = 'data-owner="' .. esc(owner) .. '"'
		end
		if rect0.failed == "unplaced" then
			attrs[#attrs + 1] = 'data-unplaced="1"'
		end
		if rect0.wEstimated or rect0.hEstimated then
			attrs[#attrs + 1] = 'data-estimated="' .. (rect0.wEstimated and "w" or "") .. (rect0.hEstimated and "h" or "") .. '"'
		end
		attrs[#attrs + 1] = 'data-strata="' .. esc(scene.strata[object]) .. '"'
		attrs[#attrs + 1] = 'data-level="' .. esc(scene.level[object]) .. '"'
		if rawget(object, "__layer") then
			attrs[#attrs + 1] = 'data-layer="' .. esc(rawget(object, "__layer")) .. '"'
		end
		attrs[#attrs + 1] = 'title="' .. esc(label .. "  [" .. tostring(kind) .. (rawget(object, "__texture") and ("] " .. tostring(rawget(object, "__texture"))) or "]")) .. '"'

		body[#body + 1] = "<div " .. concat(attrs, " ") .. ">" .. inner .. "</div>"
		report.elements = report.elements + 1
	end

	local fontDir = opts.fontDir or ""
	local html = {
		-- THE CHARSET, DECLARED. Without it the browser sniffs, and it sniffs from the first few
		-- hundred bytes: a page whose early content happens to be all ASCII came out as
		-- windows-1252 and drew every multi-byte glyph the addon ships -- the `±` of a stat
		-- row, the `▼` of the title menus -- as mojibake. The addon's own source is UTF-8, so
		-- say so rather than leaving it to the sniff (track ROT, 2026-09-09).
		'<meta charset="utf-8">',
		"<title>" .. esc(opts.title or "WowSims TBC preview") .. "</title>",
		"<style>",
		"@font-face{font-family:WowSimsPreview;font-weight:400;src:url('" .. fontDir .. "PlusJakartaSans-Regular.ttf') format('truetype')}",
		"@font-face{font-family:WowSimsPreview;font-weight:700;src:url('" .. fontDir .. "PlusJakartaSans-Bold.ttf') format('truetype')}",
		"html,body{margin:0;padding:0;background:#000}",
		"#canvas{position:relative;overflow:hidden;width:" .. num(canvasW) .. "px;height:" .. num(canvasH) .. "px;background:#0b0c10}",
		".el{position:absolute;box-sizing:border-box}",
		".cx{transform:translateX(-50%)}.cy{transform:translateY(-50%)}.cx.cy{transform:translate(-50%,-50%)}",
		".el.up{outline:1px dashed rgba(255,0,200,.9)}",
		".ph{background:repeating-linear-gradient(45deg,var(--ph),var(--ph) 3px,transparent 3px,transparent 6px);"
			.. "outline:1px solid var(--ph);overflow:hidden}",
		".phl{position:absolute;left:0;bottom:0;font:6px/6px monospace;color:#fff;background:rgba(0,0,0,.65);"
			.. "max-width:100%;overflow:hidden;white-space:nowrap}",
		opts.outline and ".el{outline:1px solid rgba(255,90,90,.5)}.k-Texture{outline-color:rgba(90,170,255,.5)}"
			.. ".k-FontString{outline-color:rgba(120,255,120,.5)}" or "",
		"</style>",
		'<div id="canvas">',
		concat(body, "\n"),
		"</div>",
	}
	return concat(html, "\n"), report
end

return R
