-- wowui/tooltip.lua: tooltip capture and hyperlink events (an area: W.use("tooltip"), after "frames").
--   * Every GameTooltip-type frame records what a control puts in it: SetOwner(owner, anchor) starts it afresh,
--     AddLine / AddDoubleLine / SetText add lines, SetSpellByID / SetItemByID / SetHyperlink record what the client
--     would fill in (the harness has no spell data), ClearLines empties it. W.tooltip(tip) reads it back:
--     { owner, anchor, lines = { left text or { left, right } }, spell, item, link, shown }.
--   * Hyperlinks: W.hyperlink(event, fs, i[, button]) fires "Enter", "Click" or "Leave" for link i of font string fs
--     on the nearest frame above fs with SetHyperlinksEnabled(true), with the client's arguments (live 12-21):
--     OnHyperlinkEnter(frame, link, text, fs, x, y, width, height), OnHyperlinkClick(frame, link, text, button, fs,
--     x, y, width, height), OnHyperlinkLeave(frame). The rect comes from the text area's W.links.
local T = {}

function T.install(W, o)
	assert(W.installed.frames, "wowui: install the frames area before tooltip")
	local host, methods, set = W.host, W.methods, W.set
	local function isTip(f)
		return rawget(f, "__stub") == "GameTooltip"
	end
	local function rec(f)
		local r = rawget(f, "__tooltip")
		if not r then
			r = { lines = {} }
			rawset(f, "__tooltip", r)
		end
		return r
	end
	-- a tooltip method on a tooltip; the host's own (a font string's SetText) on anything else
	local function tip(k, fn)
		local own = methods[k]
		set(k, function(self, ...)
			if isTip(self) then
				return fn(self, rec(self), ...)
			end
			if own then
				return own(self, ...)
			end
		end)
	end
	tip("SetOwner", function(self, r, owner, anchor)
		rawset(self, "__tooltip", { lines = {}, owner = owner, anchor = anchor })
	end)
	tip("ClearLines", function(_, r)
		r.lines, r.spell, r.item, r.link = {}, nil, nil, nil
	end)
	tip("AddLine", function(_, r, text)
		r.lines[#r.lines + 1] = text
	end)
	tip("AddDoubleLine", function(_, r, left, right)
		r.lines[#r.lines + 1] = { left, right }
	end)
	tip("SetText", function(_, r, text)
		r.lines = { text }
	end)
	tip("SetSpellByID", function(_, r, id)
		r.spell = id
	end)
	tip("SetItemByID", function(_, r, id)
		r.item = id
	end)
	tip("SetHyperlink", function(_, r, link)
		r.link = link
	end)
	tip("NumLines", function(_, r)
		return #r.lines
	end)
	tip("GetOwner", function(_, r)
		return r.owner
	end)
	set("SetHyperlinksEnabled", function(self, on)
		rawset(self, "__hyperlinks", on and true or nil)
	end)
	set("GetHyperlinksEnabled", function(self)
		return rawget(self, "__hyperlinks") == true
	end)

	--- What tooltip `t` (default: the host's GameTooltip) holds now.
	function W.tooltip(t)
		t = t or host.lookup.GameTooltip
		local r = rec(t)
		return {
			owner = r.owner,
			anchor = r.anchor,
			lines = r.lines,
			spell = r.spell,
			item = r.item,
			link = r.link,
			shown = methods.IsVisible(t),
		}
	end

	local SCRIPT = { Enter = "OnHyperlinkEnter", Click = "OnHyperlinkClick", Leave = "OnHyperlinkLeave" }
	function W.hyperlink(event, fs, i, button)
		assert(W.links, "wowui: W.hyperlink needs the text area (link rects)")
		local script = assert(SCRIPT[event], "wowui: hyperlink event is Enter, Click or Leave")
		local l = assert(W.links(fs)[i or 1], "wowui: no link " .. tostring(i or 1) .. " in that font string")
		local f = rawget(fs, "__parent")
		while f and not rawget(f, "__hyperlinks") do
			f = rawget(f, "__parent")
		end
		assert(f, "wowui: no frame above that font string has SetHyperlinksEnabled(true): the client fires nothing")
		local fn = rawget(f, "__scripts") and f.__scripts[script]
		if not fn then
			return l
		end
		if event == "Enter" then
			fn(f, l.link, l.text, fs, l.x, l.y, l.width, l.height)
		elseif event == "Click" then
			fn(f, l.link, l.text, button or "LeftButton", fs, l.x, l.y, l.width, l.height)
		else
			fn(f)
		end
		return l
	end
end

return T
