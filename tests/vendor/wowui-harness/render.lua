-- wowui/render.lua: the static-HTML snapshot of a solved scene. COPIED from tbc-new addon/test/ui_preview_render.lua
-- (MIT, written by zmsl alone), its renderer half (the solver is geometry.lua; the TGA->PNG section is left out).
-- Edits are marked "wowui". Use: local scene = G.Solve(...); local html, report = R.Render(scene, { root = f, ... }).
local G = require((...):gsub("[^.]+$", "geometry"))

local R = {}
for k, v in pairs(G) do -- wowui: the solver's names stay reachable as R.Solve, R.STRATA, ...
	R[k] = v
end

local floor = math.floor
local abs = math.abs
local max = math.max
local format = string.format
local concat = table.concat
local rawget = rawget
local sort = table.sort
local DEFAULT_STRATA, DEFAULT_LAYER, TEMPLATE_SIZE = G.DEFAULT_STRATA, G.DEFAULT_LAYER, G.TEMPLATE_SIZE
local describe = G.Describe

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

-- "Interface\AddOns\<Addon>\media\bg\x.tga" -> "media/bg/x.tga" (wowui: any addon), or nil
-- for a path the client owns (Interface\Icons\..., Interface\Buttons\..., ...).
function R.AddonTexturePath(texture)
	if type(texture) ~= "string" then
		return nil
	end
	local rel = texture:gsub("\\", "/")
	local media = rel:match("[Ii]nterface/[Aa]dd[Oo]ns/[^/]+/(.+)$")
	return media
end

-- wowui: font files a caller ships with its snapshots: R.FONT_FACES["MyFont-Bold.ttf"] = { weight = 700 }; a font
-- string whose SetFont path ends in one is drawn in it (served from opts.fontDir), any other in the fallback.
R.FONT_FACES = {}
local FONT_FAMILY = "wowuiPreview"

local function fontFor(object, PF)
	local font = rawget(object, "__font")
	local path = font and font.path
	local size = (font and font.size) or 10
	local flags = (font and font.flags) or ""
	local file = type(path) == "string" and path:gsub("\\", "/"):match("([^/]+)$") or nil
	local face = file and R.FONT_FACES[file]
	if face ~= nil then
		return FONT_FAMILY, face.weight, size, flags, file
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
	local faces, files = {}, {} -- wowui: one @font-face per caller-registered file, in a stable order
	for file in pairs(R.FONT_FACES) do
		files[#files + 1] = file
	end
	sort(files)
	for _, file in ipairs(files) do
		faces[#faces + 1] = "@font-face{font-family:" .. FONT_FAMILY .. ";font-weight:" .. (R.FONT_FACES[file].weight or 400)
			.. ";src:url('" .. fontDir .. file .. "') format('truetype')}"
	end
	local html = {
		-- THE CHARSET, DECLARED. Without it the browser sniffs, and it sniffs from the first few
		-- hundred bytes: a page whose early content happens to be all ASCII came out as
		-- windows-1252 and drew every multi-byte glyph the addon ships -- the `±` of a stat
		-- row, the `▼` of the title menus -- as mojibake. The addon's own source is UTF-8, so
		-- say so rather than leaving it to the sniff (track ROT, 2026-09-09).
		'<meta charset="utf-8">',
		"<title>" .. esc(opts.title or "wowui snapshot") .. "</title>",
		"<style>",
		concat(faces) .. "html,body{margin:0;padding:0;background:#000}",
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
