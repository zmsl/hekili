-- wowui/core.lua: the area registry, the opt-in install into a host's stub frames, and reset.
--
-- A host (an addon's test stub) owns its frames; the harness only adds behaviour when a test asks for it:
--
--   local core = require("wowui.core")          -- or the vendored path: every file finds its siblings itself
--   local W = core.new({ methods = M, frames = list, create = factory, root = UIParent, lookup = env })
--   W.use("text", { charW = 7, lineH = 14 })      -- measuring font strings
--   W.use("frames")                               -- recorder + live geometry (rect, inset, gap)
--   W.reset()                                     -- the host's methods exactly as they were before
--
-- Nothing changes for a host that never calls core.new + use. See README.md for the raw fields an area reads and
-- writes on host frames, and for adding an area of your own (core.register).
local PREFIX = (...):match("^(.-)[^.]*$")

local C = { areas = {} }

--- Registers an area: `area.install(W, opts)` adds methods through W.set and API onto W.
function C.register(name, area)
	C.areas[name] = area
end

local function area(name)
	local a = C.areas[name] or require(PREFIX .. name) -- a built-in area: a sibling file
	assert(type(a) == "table" and a.install, "wowui: no installable area named " .. tostring(name))
	C.areas[name] = a
	return a
end

--- One harness instance over one host. host = { methods (the shared stub method table), frames (the host's
--- creation-ordered frame list), create(kind, name, parent) (its frame factory), root (its UIParent), lookup
--- (global names: the addon's env, default _G), rootWidth, rootHeight }.
function C.new(host)
	assert(type(host) == "table" and type(host.methods) == "table", "wowui: core.new needs host.methods")
	local W = { host = host, methods = host.methods, installed = {} }
	local saved = {} -- method name -> { the host's own value } before the first area replaced it
	--- Sets host method `name`; reset puts the host's own back.
	function W.set(name, fn)
		if not saved[name] then
			saved[name] = { rawget(W.methods, name) }
		end
		W.methods[name] = fn
	end
	local given = {} -- area name -> the options it was installed with
	--- Installs area `name` once; returns W. Again with no options or the same options: a no-op; with other options:
	--- an error (a second H.FontMetrics(8, 14) must not be silently ignored). Functions compare by identity on
	--- purpose: a new closure is another callback, and keeping the first would silently never call it.
	function W.use(name, opts)
		if W.installed[name] and opts == nil then
			return W
		end
		opts = opts or {}
		if W.installed[name] then
			local old = given[name]
			for k, v in pairs(opts) do
				if old[k] ~= v then
					error(("wowui: %s is installed with other options (%s %s, not %s)%s"):format(
						name, tostring(k), tostring(old[k]), tostring(v), type(v) == "function"
							and ": a new function is another callback; keep W from the first install" or ""), 2)
				end
			end
			for k, v in pairs(old) do
				if opts[k] == nil then
					error(("wowui: %s is installed with other options (%s %s, not nil)"):format(name, tostring(k), tostring(v)), 2)
				end
			end
			return W
		end
		area(name).install(W, opts)
		W.installed[name], given[name] = true, opts
		return W
	end
	--- Every host method an area replaced, back to the host's own; the areas' API stays on W but is off.
	function W.reset()
		for name, v in pairs(saved) do
			W.methods[name] = v[1]
		end
		saved, W.installed, given = {}, {}, {}
	end
	return W
end

--- A minimal host for a test that has no stub of its own (the harness's own specs use it): frames with scripts,
--- parents and names; UIParent 1024 x 768. Unknown methods are nil, as on a strict client.
function C.host(o)
	o = o or {}
	local methods, frames = {}, {}
	local mt = { __index = methods }
	local function create(kind, name, parent)
		local f = setmetatable({ __stub = kind, __name = name, __parent = parent, __scripts = {} }, mt)
		frames[#frames + 1] = f
		return f
	end
	function methods.SetScript(self, s, fn)
		self.__scripts[s] = fn
	end
	function methods.GetScript(self, s)
		return self.__scripts[s]
	end
	function methods.GetParent(self)
		return rawget(self, "__parent")
	end
	function methods.ClearAllPoints() end
	local root = create("Frame", "UIParent")
	root.__width, root.__height = o.rootWidth or 1024, o.rootHeight or 768
	return {
		methods = methods,
		frames = frames,
		create = create,
		root = root,
		lookup = { UIParent = root },
		rootWidth = root.__width,
		rootHeight = root.__height,
	}
end

return C
