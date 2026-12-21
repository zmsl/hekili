-- wowui/sealed.lua: the sealed env (an area: W.use("sealed"), after "frames"). W.sealed(opts, fn) runs fn (a control
-- opened, edited, closed) and fails on any write outside the control's own frames and result fields:
--   * a new global in `opts.env` (default: the host's lookup) is refused at the write; a changed or removed global is
--     found after the run. A frame made in the run may take its own name as a global (CreateFrame does that).
--   * every other global table (not a frame) is compared one level deep: a registry insert (UISpecialFrames,
--     StaticPopupDialogs) or a field set on an addon's global table.
--   * `opts.saved`: global names of saved variables; their tables are compared deeply (rawset and metatable-free
--     writes included). `opts.watch` = { label = table }: more tables, compared deeply, or `opts.depth[label]` levels
--     deep (1: the table's own fields; for a namespace whose deeper tables are live state).
--   * every frame that existed before the run and is not in `opts.own` (with its descendants) or `opts.allow` (a
--     shared frame the control may use, as a tooltip): its raw fields, which the frames area records every recorded
--     mutation into (points, sizes, shown, text, strata, scripts, the setter log), compared deeply; and the setters a
--     host stub drops without recording (REFUSED below) are refused at the call, also where the frame carries the
--     method as a field of its own (an event layer that shadows RegisterEvent per frame).
--   * `opts.hide`: names that read nil for the run (a global name, or { table, key }); put back afterwards. A hidden
--     table is compared one level deep too: code that kept a reference at file load still reaches it.
-- A refusal at the write or the call raises there AND is kept: a pcall or an error handler (AceGUI's safecall) that
-- swallows it still fails the run. Frames made during the run are the control's own. fn's own error is re-raised
-- after the env is put back, with anything refused appended.
-- Limits: writes to upvalues, to tables nobody listed below the first level, and setters outside REFUSED that a host's
-- stub drops are not seen.
local S = {}

-- fields the harness itself writes on every frame while it reads (the scene's order and kind, the settle's report)
local BOOKKEEPING = { __order = true, __kind = true, __reported = true }

local function isFrame(v)
	return type(v) == "table" and rawget(v, "__stub") ~= nil
end

local function show(v)
	if type(v) == "string" then
		return v
	end
	if type(v) == "table" then
		return isFrame(v) and ("frame " .. tostring(rawget(v, "__name") or "?")) or "table"
	end
	return tostring(v)
end

local function key(path, k)
	if type(k) == "string" and k:match("^[%a_][%w_]*$") then
		return path == "" and k or (path .. "." .. k)
	end
	return path .. "[" .. show(k) .. "]"
end

-- a copy of raw contents (metatables ignored, as the client's save ignores them), `depth` levels deep (nil: all);
-- frames, and tables below the depth, stay by identity
local function copy(v, seen, depth)
	if type(v) ~= "table" or isFrame(v) or depth == 0 then
		return v
	end
	if seen[v] then
		return seen[v]
	end
	local c = {}
	seen[v] = c
	for k, x in next, v do
		c[k] = copy(x, seen, depth and depth - 1)
	end
	return c
end

-- differences between a snapshot (copied to `depth`) and the live value, as "path (old -> new)"
local function diff(old, new, path, out, seen, depth)
	if depth ~= 0 and type(old) == "table" and type(new) == "table" and not isFrame(old) and not isFrame(new) then
		if seen[old] then
			return
		end
		seen[old] = true
		local d = depth and depth - 1
		for k, x in next, old do
			diff(x, rawget(new, k), key(path, k), out, seen, d)
		end
		for k, x in next, new do
			if rawget(old, k) == nil then
				diff(nil, x, key(path, k), out, seen, d)
			end
		end
	elseif old ~= new then
		out[#out + 1] = ("%s (%s -> %s)"):format(path, show(old), show(new))
	end
end

-- a frame's raw fields: the harness's records (__points, __shown, __calls, ...) deeply, the host's own fields (a
-- widget back-reference, a label) by identity, so a snapshot never walks a whole widget tree
local function deep(k)
	return type(k) == "string" and k:sub(1, 2) == "__"
end
local function frameSnap(f)
	local c = {}
	for k, v in next, f do
		if not BOOKKEEPING[k] then
			c[k] = deep(k) and copy(v, {}) or v
		end
	end
	return c
end
local function frameDiff(old, f, out)
	for k, v in next, f do
		if not BOOKKEEPING[k] and old[k] == nil then
			diff(nil, v, key("", k), out, {})
		end
	end
	for k, v in next, old do
		if deep(k) then
			diff(v, rawget(f, k), key("", k), out, {})
		elseif rawget(f, k) ~= v then
			out[#out + 1] = ("%s (%s -> %s)"):format(key("", k), show(v), show(rawget(f, k)))
		end
	end
end

-- setters a host stub may drop without recording: refused at the call on another control's frame during a run
local REFUSED = {
	"SetChecked", "SetValue", "SetMinMaxValues", "SetValueStep", "Enable", "Disable", "SetEnabled", "SetAlpha",
	"SetTexture", "SetAtlas", "SetNormalTexture", "SetPushedTexture", "SetHighlightTexture", "SetDisabledTexture",
	"SetCheckedTexture", "SetDisabledCheckedTexture", "SetStatusBarTexture", "SetThumbTexture", "SetFont",
	"SetFontObject", "SetNormalFontObject", "SetHighlightFontObject", "SetDisabledFontObject", "LockHighlight",
	"UnlockHighlight", "SetButtonState", "RegisterEvent", "RegisterUnitEvent", "UnregisterEvent", "UnregisterAllEvents",
	"SetAttribute", "StartMoving", "StartSizing", "StopMovingOrSizing", "SetMovable", "SetResizable", "Show", "Hide",
}

function S.install(W, o)
	assert(W.installed.frames, "wowui: install the frames area before sealed (it compares the frames' records)")
	local host = W.host
	local run -- the run in progress: { foreign = { [frame] = snapshot }, refused = { lines } }
	local refusers = {} -- name -> { [the host's function] = its refuser }: one closure each, kept across runs
	local function refuser(name, fn)
		local byFn = refusers[name]
		if not byFn then
			byFn = {}
			refusers[name] = byFn
		end
		if not byFn[fn] then
			byFn[fn] = function(self, ...)
				if run and run.foreign[self] then
					local line = ("frame %s: %s (refused at the call)"):format(tostring(rawget(self, "__name") or "?"), name)
					run.refused[#run.refused + 1] = line
					error("wowui sealed: " .. line, 2)
				end
				return fn(self, ...)
			end
		end
		return byFn[fn]
	end

	--- Runs fn sealed (see the file header) and returns its results; raises listing every write outside.
	function W.sealed(opts, fn)
		opts = opts or {}
		local env = opts.env or host.lookup or _G
		local frames, n0 = host.frames, #host.frames
		local hidden = {}
		for _, h in ipairs(opts.hide or {}) do
			local t, k = env, h
			if type(h) == "table" then
				t, k = h[1], h[2]
			end
			local v = rawget(t, k)
			hidden[#hidden + 1] = { t, k, v, type(v) == "table" and not isFrame(v) and copy(v, {}, 1) or nil }
			rawset(t, k, nil)
		end
		local mine = {}
		for _, f in ipairs(opts.own or {}) do
			mine[f] = true
		end
		for _, f in ipairs(opts.allow or {}) do
			mine[f] = true
		end
		local function owned(f)
			local node = f
			while node do
				if mine[node] then
					return true
				end
				node = rawget(node, "__parent")
			end
			return false
		end
		local before = { env = {}, tables = {}, saved = {}, watch = {}, frames = {} }
		for _, name in ipairs(opts.saved or {}) do
			before.saved[name] = copy(rawget(env, name), {})
		end
		for k, v in next, env do
			before.env[k] = v
			if type(v) == "table" and v ~= env and not isFrame(v) and not before.saved[k] then
				before.tables[k] = copy(v, {}, 1)
			end
		end
		local depth = opts.depth or {}
		for label, t in pairs(opts.watch or {}) do
			before.watch[label] = copy(t, {}, depth[label])
		end
		for i = 1, n0 do
			local f = frames[i]
			if not owned(f) then
				before.frames[f] = frameSnap(f)
			end
		end
		local made, pre = {}, {}
		for i = 1, n0 do
			pre[frames[i]] = true
		end
		local function madeHere(v) -- a host's CreateFrame may set the global before it lists the frame
			return isFrame(v) and not pre[v]
		end
		local refused = {}
		local mt = getmetatable(env)
		local guard = {}
		for k, v in pairs(mt or {}) do
			guard[k] = v
		end
		guard.__newindex = function(t, k, v)
			if madeHere(v) and rawget(v, "__name") == k then
				made[k] = v
				return rawset(t, k, v)
			end
			refused[#refused + 1] = ("global %s (refused at the write)"):format(tostring(k))
			error(("wowui sealed: write to global %s outside the control"):format(tostring(k)), 2)
		end
		setmetatable(env, guard)
		-- the dropped setters, for the run only: on the method table (a lazy host stub makes its method first, a
		-- strict one without it stays without), and on each foreign frame that carries one as a field of its own
		local methods, undo = W.methods, {}
		for _, k in ipairs(REFUSED) do
			if rawget(methods, k) == nil and frames[1] then
				local _ = frames[1][k]
			end
			local m = rawget(methods, k)
			if type(m) == "function" then
				undo[#undo + 1] = { methods, k, m }
				W.set(k, refuser(k, m))
			end
			for f in next, before.frames do
				local own = rawget(f, k)
				if type(own) == "function" then
					undo[#undo + 1] = { f, k, own }
					rawset(f, k, refuser(k, own))
				end
			end
		end
		run = { foreign = before.frames, refused = refused }
		local res = { pcall(fn) }
		run = nil
		for i = #undo, 1, -1 do
			local u = undo[i]
			if u[1] == methods then
				W.set(u[2], u[3])
			else
				rawset(u[1], u[2], u[3])
			end
		end
		local out = {}
		for _, line in ipairs(refused) do
			out[#out + 1] = line
		end
		if res[1] then
			for k, v in next, env do
				if before.env[k] ~= v and made[k] ~= v then
					out[#out + 1] = ("global %s (%s -> %s)"):format(tostring(k), show(before.env[k]), show(v))
				end
			end
			for k, v in next, before.env do
				if rawget(env, k) == nil then
					out[#out + 1] = ("global %s (%s -> nil)"):format(tostring(k), show(v))
				end
			end
			for name, old in pairs(before.tables) do
				if rawget(env, name) == before.env[name] then -- a replaced table is reported as a changed global
					diff(old, before.env[name], name, out, {}, 1)
				end
			end
			for _, h in ipairs(hidden) do -- hidden, but a reference kept from file load still reaches it
				if h[4] then
					diff(h[4], h[3], tostring(h[2]), out, {}, 1)
				end
			end
			for name, old in pairs(before.saved) do
				diff(old, rawget(env, name), name, out, {})
			end
			for label, old in pairs(before.watch) do
				diff(old, opts.watch[label], label, out, {}, depth[label])
			end
			for i = 1, n0 do
				local f = frames[i]
				local old = before.frames[f]
				if old then
					local fout = {}
					frameDiff(old, f, fout)
					for _, line in ipairs(fout) do
						out[#out + 1] = ("frame %s: %s"):format(tostring(rawget(f, "__name") or "?"), line)
					end
				end
			end
		end
		setmetatable(env, mt)
		for i = #hidden, 1, -1 do
			rawset(hidden[i][1], hidden[i][2], hidden[i][3])
		end
		if not res[1] then
			if #out > 0 then
				error(tostring(res[2]) .. "\nwowui sealed: refused in the run:\n  " .. table.concat(out, "\n  "), 0)
			end
			error(res[2], 0)
		end
		if #out > 0 then
			table.sort(out)
			error("wowui sealed: writes outside the control:\n  " .. table.concat(out, "\n  "), 2)
		end
		return unpack(res, 2, table.maxn(res))
	end
end

return S
