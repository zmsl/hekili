-- wowui/scripts.lua: the scripts the client calls by itself (an area: W.use("scripts"), after "frames").
--   * OnShow / OnHide, synchronously inside Show/Hide/SetShown/SetParent, for the frame and every descendant whose
--     visibility changed (a frame hidden by its parent gets OnHide too; a shown frame under a hidden parent gets no
--     OnShow until the parent shows). Parents before children, then creation order.
--   * OnSizeChanged, deferred: a size change fires nothing until W.settle(), the next frame's layout pass. A settle
--     does nothing when nothing was recorded since the last one; else it reads only the watch list (the frames that
--     set an OnSizeChanged script) and fires OnSizeChanged(w, h) on every visible one whose solved size differs
--     from the size it last reported (the first rectangle counts), parents before children, then creation order; a
--     handler that resizes more frames gets another pass, until nothing changes. No pcall: a handler's error is the
--     test's error. A layout that never settles raises after `o.passes` passes (default 20).
--   * OnUpdate, by W.tick(dt[, root]): one frame's OnUpdate scripts (each visible frame's, under `root` when given,
--     creation order), then the settle. A host's fix deferred to the next OnUpdate (AceGUI's ScrollFrame shows or
--     hides its bar there after a resize) lands only through a tick; resizeSweep ticks after each step's settle.
-- Assumed, not probed in game: the parent-first order within one pass, that a hidden frame reports its size once it
-- is visible again, and creation order among OnUpdate scripts.
local G = require((...):gsub("[^.]+$", "geometry"))

local S = {}

function S.install(W, o)
	assert(W.installed.frames, "wowui: install the frames area before scripts (it reads the solved scene)")
	local host, methods, set = W.host, W.methods, W.set
	local maxPasses = o.passes or 20

	local function depth(f)
		local n, node = 0, rawget(f, "__parent")
		while node do
			n, node = n + 1, rawget(node, "__parent")
		end
		return n
	end
	local function index(list)
		local at = {}
		for i, f in ipairs(host.frames) do
			at[f] = i
		end
		table.sort(list, function(a, b)
			local da, db = depth(a), depth(b)
			if da ~= db then
				return da < db
			end
			return at[a] < at[b]
		end)
		return list
	end
	local function scriptOf(f, name)
		local s = rawget(f, "__scripts")
		return s and s[name]
	end
	local function under(f, root) -- f is root or one of its descendants
		local node = f
		while node do
			if node == root then
				return true
			end
			node = rawget(node, "__parent")
		end
		return false
	end
	-- nothing can change visibility under `self`: a Hide on what is not visible, a Show on what is shown already or
	-- sits under a hidden parent (the fast path for the many Show/Hide calls a layout makes)
	local function still(k, self)
		if k == "Hide" then
			return not methods.IsVisible(self)
		end
		if k == "Show" then
			local p = rawget(self, "__parent")
			return methods.IsShown(self) or (p ~= nil and not methods.IsVisible(p))
		end
		return false
	end
	local function around(k)
		local own = methods[k]
		set(k, function(self, ...)
			if still(k, self) then
				return own(self, ...)
			end
			local was = {}
			for _, f in ipairs(host.frames) do
				if (scriptOf(f, "OnShow") or scriptOf(f, "OnHide")) and under(f, self) then
					was[f] = methods.IsVisible(f)
				end
			end
			local r = own(self, ...)
			local hide, show = {}, {}
			for f, before in pairs(was) do
				local now = methods.IsVisible(f)
				if before and not now and scriptOf(f, "OnHide") then
					hide[#hide + 1] = f
				elseif now and not before and scriptOf(f, "OnShow") then
					show[#show + 1] = f
				end
			end
			for _, f in ipairs(index(hide)) do
				scriptOf(f, "OnHide")(f)
			end
			for _, f in ipairs(index(show)) do
				scriptOf(f, "OnShow")(f)
			end
			return r
		end)
	end
	for _, k in ipairs({ "Show", "Hide", "SetParent" }) do
		around(k)
	end
	set("SetShown", function(self, on) -- through the wrapped Show/Hide
		if on then
			return methods.Show(self)
		end
		return methods.Hide(self)
	end)

	-- the watch list: frames that ever had an OnSizeChanged script (kept by SetScript/HookScript, seeded from the
	-- frames made before the install), in creation order; a settle reads only these
	local watched, isWatched = {}, {}
	local function watch(f)
		if not isWatched[f] then
			isWatched[f] = true
			watched[#watched + 1] = f
		end
	end
	for _, f in ipairs(host.frames) do
		if scriptOf(f, "OnSizeChanged") then
			watch(f)
		end
	end
	for _, k in ipairs({ "SetScript", "HookScript" }) do
		local own = methods[k]
		set(k, function(self, name, fn, ...)
			if name == "OnSizeChanged" and fn then
				watch(self)
			end
			if own then
				return own(self, name, fn, ...)
			end
		end)
	end
	local settled -- the scene the last settle saw: the same scene means nothing was recorded since
	--- The next frame's layout pass: OnSizeChanged on every visible frame whose size changed. Returns the passes
	--- that fired something (0: nothing changed).
	function W.settle()
		for pass = 1, maxPasses + 1 do
			local scene = W.scene()
			if scene == settled then
				return pass - 1
			end
			settled = scene
			local due = {}
			for _, f in ipairs(watched) do
				if scriptOf(f, "OnSizeChanged") and methods.IsVisible(f) then
					due[#due + 1] = f
				end
			end
			local fired = {}
			for _, f in ipairs(index(due)) do
				local r = W.solved(f)
				if not r.failed and (r.placed or r.root) and r.widthKnown and r.heightKnown then
					local last = rawget(f, "__reported")
					if not last or last[1] ~= r.width or last[2] ~= r.height then
						if pass > maxPasses then
							fired[#fired + 1] = (G.Describe(f, W.PF))
						else
							rawset(f, "__reported", { r.width, r.height })
							scriptOf(f, "OnSizeChanged")(f, r.width, r.height)
							fired[#fired + 1] = f
						end
					end
				end
			end
			if #fired == 0 then
				return pass - 1
			end
			if pass > maxPasses then
				error(("wowui: OnSizeChanged did not settle after %d passes (still changing: %s)"):format(
					maxPasses, table.concat(fired, ", ")), 2)
			end
		end
	end
	--- One frame: OnUpdate(frame, dt) on every visible frame that has one (under `root` when given; dt default 1/60),
	--- listed before any runs (a handler may clear its own), then W.settle(). Returns the settle's passes.
	function W.tick(dt, root)
		local due = {}
		for _, f in ipairs(host.frames) do
			if scriptOf(f, "OnUpdate") and methods.IsVisible(f) and (not root or under(f, root)) then
				due[#due + 1] = f
			end
		end
		for _, f in ipairs(due) do
			local fn = scriptOf(f, "OnUpdate")
			if fn and methods.IsVisible(f) then
				fn(f, dt or 1 / 60)
			end
		end
		return W.settle()
	end
end

return S
