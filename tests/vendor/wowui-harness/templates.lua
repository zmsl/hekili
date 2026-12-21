-- wowui/templates.lua: the parts Blizzard's XML templates give a frame (an area: W.use("templates"), after
-- "frames"). The host's CreateFrame calls W.template(frame, templateName) when this area is installed, so a frame
-- made from a template gets the template's size, its named and parentKey children and their anchors, as the
-- client's XML would. Only the templates listed here (each from the client's own XML, cited); a frame made before
-- the install, or from a template not listed, gets nothing (the host's stub as before).
local T = {}

-- name -> { size = { w, h }, parts = { { keys, kind, name ("$parent" + suffix), size, points (relativeTo: a key of
-- an earlier part, or nil for the frame), hidden, nowrap } } }
T.TEMPLATES = {
	-- Blizzard_FrameXML/DeprecatedTemplates.xml:115 (+ OptionsListButton_OnLoad: text = Text, its RIGHT on Toggle)
	OptionsListButtonTemplate = {
		size = { 175, 18 },
		parts = {
			{ keys = { "Toggle", "toggle" }, kind = "Button", size = { 14, 14 }, hidden = true,
				points = { { "TOPRIGHT", nil, "TOPRIGHT", -6, -1 } } },
			{ keys = { "Text", "text" }, kind = "FontString", name = "Text", nowrap = true,
				points = { { "RIGHT", "Toggle", "LEFT", -2, 0 } } },
		},
	},
}

function T.install(W, o)
	assert(W.installed.frames, "wowui: install the frames area before templates")
	local host, methods = W.host, W.methods
	--- Builds template `name`'s parts on `f` (a no-op for a template the harness does not know); returns f.
	function W.template(f, name)
		local t = T.TEMPLATES[name]
		if not t then
			return f
		end
		if t.size then
			methods.SetSize(f, t.size[1], t.size[2])
		end
		local fname = rawget(f, "__name")
		for _, p in ipairs(t.parts) do
			local pname = p.name and fname and (fname .. p.name) or nil
			local part
			if p.kind == "FontString" then
				part = methods.CreateFontString(f, pname)
			elseif p.kind == "Texture" then
				part = methods.CreateTexture(f, pname)
			else
				part = host.create(p.kind, pname, f)
			end
			if pname and host.lookup then
				rawset(host.lookup, pname, part)
			end
			for _, k in ipairs(p.keys) do
				rawset(f, k, part)
			end
			if p.size then
				methods.SetSize(part, p.size[1], p.size[2])
			end
			for _, pt in ipairs(p.points or {}) do
				methods.SetPoint(part, pt[1], pt[2] and rawget(f, pt[2]) or f, pt[3], pt[4], pt[5])
			end
			if p.hidden then
				methods.Hide(part)
			end
			if p.nowrap then
				methods.SetWordWrap(part, false)
			end
		end
		return f
	end
end

return T
