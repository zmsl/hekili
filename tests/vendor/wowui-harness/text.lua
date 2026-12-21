-- wowui/text.lua: the uniform font-metric model (an area: W.use("text", { charW = 7, lineH = 14 })). Font strings
-- that measure: each keeps its text and width; a visible character is `charW` units wide, an inline texture (|T..|t,
-- |A..|a) one `lineH` square; colour, link and |W/|w codes take no room. Text wraps greedily at spaces into `lineH`
-- lines at the width last set; a |W..|w group never breaks, and a unit wider than the width is truncated
-- (IsTruncated, as the client's "..."). A character is one UTF-8 character (an accented letter is one); a CJK
-- character (or a full-width sign) is two wide and the line may break after it, as the client wraps Chinese.
-- Not the client's font engine: pixel truth stays in game. Moved here verbatim from the host stub that proved it.
local T = {}

--- `t` as the client draws its plural code |4singular:plural; (GlobalStrings SECONDS "|4Second:Seconds;"): the form
--- follows the last number before the code, texture codes skipped, colour codes NOT (a number straight after a colour
--- whose hex ends in digits, "|cffffd1001", reads as 1001); exactly 1 is singular.
--- shortcut: one rule for every language (no French 0, no Russian three forms); upgrade if a language needs it.
function T.Plural(t)
	return (
		t:gsub("()|4([^:;|]*):([^;|]*);", function(at, one, many)
			local before = t:sub(1, at - 1):gsub("|[TA].-|[ta]", "")
			local n = before:match("(%d[%d.]*)[^%d]*$")
			return n and tonumber(n) == 1 and one or many
		end)
	)
end

--- Installs the measuring font-string methods. o = { charW, lineH }.
function T.install(W, o)
	assert(not W.installed.frames, "wowui: install the text area before frames (frames chains its SetWidth/SetText)")
	local charW, lineH = o.charW, o.lineH
	assert(type(charW) == "number" and type(lineH) == "number", "text area: charW and lineH are numbers")
	local methods, set = W.methods, W.set
	local CJK = "[\227-\233\239][\128-\191][\128-\191]"
	local function units(t)
		t = T.Plural(t)
		t = t:gsub(CJK, "%0\3") -- a break after each CJK character
		t = t:gsub("|W(.-)|w", function(inner)
			return (inner:gsub(" ", "\2"):gsub("\3", ""))
		end)
		t = t:gsub("|T.-|t", "\1"):gsub("|A.-|a", "\1")
		t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h", ""):gsub("|h", "")
		return t
	end
	local function width(u)
		local glyphs = select(2, u:gsub("\1", ""))
		local chars = select(2, u:gsub("[^\128-\191\3]", ""))
		local wide = select(2, u:gsub("[\227-\233\239]", ""))
		return (chars - glyphs + wide) * charW + glyphs * lineH
	end
	local function lines(self, wrapAt) -- at its SetWidth, or at `wrapAt` (a width two anchors give it)
		local t, w = units(rawget(self, "__text") or ""), wrapAt or rawget(self, "__w")
		if t == "" then
			return 0, false
		end
		local n, cur, cut, gap = 1, 0, false, 0
		local space = width(" ")
		for word, sep in t:gmatch("([^ \3]*)([ \3]?)") do
			if word ~= "" then
				local ww = width(word)
				if w and ww > w then
					cut = true
				end
				if cur > 0 and w and cur + gap + ww > w then
					n, cur = n + 1, ww
				else
					cur = cur + (cur > 0 and gap or 0) + ww
				end
				gap = 0
			end
			if sep == " " then
				gap = space
			end
		end
		return n, cut
	end
	set("SetText", function(self, t)
		rawset(self, "__text", t ~= nil and tostring(t) or nil)
	end)
	set("GetText", function(self)
		return rawget(self, "__text") or ""
	end)
	set("SetWidth", function(self, w)
		rawset(self, "__w", w)
	end)
	set("GetUnboundedStringWidth", function(self)
		return width(units(rawget(self, "__text") or ""))
	end)
	set("GetStringWidth", function(self)
		local u, w = methods.GetUnboundedStringWidth(self), rawget(self, "__w")
		return w and math.min(u, w) or u
	end)
	set("GetStringHeight", function(self)
		return (lines(self)) * lineH
	end)
	set("GetNumLines", function(self)
		return (lines(self))
	end)
	set("IsTruncated", function(self)
		return select(2, lines(self))
	end)
	-- its word wrap (the client's default: on); a first rawset allocates, so it lives here, not in a host's hot path
	set("SetWordWrap", function(self, on)
		rawset(self, "__nowrap", not on or nil)
	end)
	set("CanWordWrap", function(self)
		return not rawget(self, "__nowrap")
	end)

	--- The extents of font string `fs` wrapped at width `w` (nil: its SetWidth): { width (unbounded), height, lines,
	--- truncated }. The GetStringHeight METHOD reads SetWidth only (a host's layout sets it before measuring).
	function W.measure(fs, w)
		local n, cut = lines(fs, w)
		return { width = methods.GetUnboundedStringWidth(fs), height = n * lineH, lines = n, truncated = cut }
	end
	--- W.measure at the width it wraps at: two anchors' span when the frames area solved one, else its SetWidth.
	function W.text(fs)
		return W.measure(fs, W.textWidth and W.textWidth(fs) or nil)
	end
	W.lineH = lineH
end

return T
