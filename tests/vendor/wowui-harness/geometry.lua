-- wowui/geometry.lua: the anchor solver. COPIED from tbc-new addon/test/ui_preview_render.lua (MIT, written by zmsl
-- alone), its solver half; the renderer half is render.lua. Edits are marked "wowui". Original header follows.
-- addon/test/ui_preview_render.lua: the anchor solver and the static-HTML renderer behind
-- addon/test/ui_preview.lua. UI-DESIGN.md §7 -- test-side tooling only; nothing here is
-- shipped in the addon and nothing in the addon knows it exists.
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
-- toolkit it was written for used (its window and text-popup close buttons).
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
-- the original toolkit's tab bar and every table row were built.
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
	-- wowui: the root's own live size first (a test resizes the screen), then the caller's default
	local rootWidth = (root and rawget(root, "__width")) or opts.rootWidth or 1024
	local rootHeight = (root and rawget(root, "__height")) or opts.rootHeight or 768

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
	-- a HORIZONTAL scroll frame (a horizontal scroll area), moved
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
		local ownPoints = #points > 0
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
		local via, unsure -- wowui: a failed relative fails this object; a far edge of an unsized relative is a guess
		for i = 1, #points do
			local p = points[i]
			local anchor = R.ANCHORS[tostring(p.point):upper()]
			local relAnchor = R.ANCHORS[tostring(p.relativePoint):upper()]
			local rel = resolveRelative(object, p.relativeTo)
			if anchor ~= nil and relAnchor ~= nil and rel ~= nil then
				local relRect = rectOf(rel)
				if relRect.failed then
					via = via or (describe(rel, PF))
				elseif relAnchor[1] > 0 and not relRect.widthKnown then
					unsure = unsure or ("anchored to " .. describe(rel, PF) .. ", which has no width")
				elseif relAnchor[2] > 0 and not relRect.heightKnown then
					unsure = unsure or ("anchored to " .. describe(rel, PF) .. ", which has no height")
				end
				-- x moves right, y moves UP in the game; this space has y going down.
				insert(hCons, { a = anchor[1], t = relRect.left + relAnchor[1] * relRect.width + p.x })
				insert(vCons, { a = anchor[2], t = relRect.top + relAnchor[2] * relRect.height - p.y })
			end
		end

		-- A font string with no SetWidth/SetHeight still has a size in the client; estimate it.
		local useW, useH = explicitW, explicitH
		local wEstimated, hEstimated = false, false
		if rawget(object, "__kind") == "FontString" then
			local estW, estH -- wowui: the host's own text metrics first (the text area, or the host's measure)
			-- wowui: a width set by two anchors wraps the text as a SetWidth would
			local spanned = solveAxis(hCons, explicitW)
			local textW = (spanned.known and spanned.fromPoints) and spanned.size or explicitW
			if PF and PF.TextSize then
				estW, estH = PF.TextSize(object, textW)
			end
			if estW == nil then
				estW, estH = estimateText(object, textW, PF)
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
			wFromPoints = h.fromPoints or nil,
			unsure = unsure,
		}
		-- wowui: a scroll child with points of its own sits in its scroll frame's scrolled space: the offsets move it
		local sf = parentOf(object)
		if ownPoints and sf ~= nil and rawget(sf, "__scrollChild") == object then
			local values = rawget(sf, "__values") or {}
			rect.left, rect.top = rect.left - (values.hscroll or 0), rect.top - (values.scroll or 0)
		end
		if via then -- wowui: the client gives an object on an unplaced relative no rectangle either
			rect.failed, rect.via = "unplaced", via
			insert(scene.unplaced, { object = object, label = (describe(object, PF)) })
		elseif not h.placed and not v.placed then
			rect.failed = "unplaced"
			insert(scene.unplaced, { object = object, label = (describe(object, PF)) })
		end
		if scene.rect[object] ~= nil then -- wowui: marked as a cycle while it was being solved: keep the mark
			state[object] = "done"
			return scene.rect[object]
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


-- wowui: the renderer (render.lua) reads these
R.DEFAULT_STRATA, R.DEFAULT_LAYER, R.TEMPLATE_SIZE = DEFAULT_STRATA, DEFAULT_LAYER, TEMPLATE_SIZE

return R
