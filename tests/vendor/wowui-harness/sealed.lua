-- wowui/sealed.lua: the sealed env (an area: W.use("sealed"), after "frames"). W.sealed(opts, fn) runs fn (a control
-- opened, edited, closed) and fails on any write outside the control's own frames and result fields:
--   * a new global in `opts.env` (default: the host's lookup) fails at the write; a changed or removed global is
--     found after the run. A frame made in the run may take its own name as a global (CreateFrame does that).
--   * `opts.saved`: global names of saved variables; their tables are compared deeply (rawset and metatable-free
--     writes included). `opts.watch` = { label = table }: more tables compared deeply (another control's widget).
--   * every frame that existed before the run and is not in `opts.own` (with its descendants) or `opts.allow` (a
--     shared frame the control may use, as a tooltip): its raw fields, which the frames area records every recorded
--     mutation into (points, sizes, shown, text, strata, scripts, the setter log), compared deeply.
--   * `opts.hide`: names that read nil for the run (a global name, or { table, key }); put back afterwards.
-- Frames made during the run are the control's own. fn's own error is re-raised after the env is put back.
-- Limits: writes to upvalues and to tables nobody listed are not seen; nor are mutations a host's stub drops without
-- recording (a no-op method).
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

-- a deep copy of raw contents (metatables ignored, as the client's save ignores them); frames stay by identity
local function copy(v, seen)
	if type(v) ~= "table" or isFrame(v) then
		return v
	end
	if seen[v] then
		return seen[v]
	end
	local c = {}
	seen[v] = c
	for k, x in next, v do
		c[k] = copy(x, seen)
	end
	return c
end

-- differences between a snapshot and the live value, as "path (old -> new)"
local function diff(old, new, path, out, seen)
	if type(old) == "table" and type(new) == "table" and not isFrame(old) and not isFrame(new) then
		if seen[old] then
			return
		end
		seen[old] = true
		for k, x in next, old do
			diff(x, rawget(new, k), key(path, k), out, seen)
		end
		for k, x in next, new do
			if rawget(old, k) == nil then
				diff(nil, x, key(path, k), out, seen)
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

function S.install(W, o)
	assert(W.installed.frames, "wowui: install the frames area before sealed (it compares the frames' records)")
	local host = W.host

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
			hidden[#hidden + 1] = { t, k, rawget(t, k) }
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
		local before = { env = {}, saved = {}, watch = {}, frames = {} }
		for k, v in next, env do
			before.env[k] = v
		end
		for _, name in ipairs(opts.saved or {}) do
			before.saved[name] = copy(rawget(env, name), {})
		end
		for label, t in pairs(opts.watch or {}) do
			before.watch[label] = copy(t, {})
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
			error(("wowui sealed: write to global %s outside the control"):format(tostring(k)), 2)
		end
		setmetatable(env, guard)
		local res = { pcall(fn) }
		local out = {}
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
			for name, old in pairs(before.saved) do
				diff(old, rawget(env, name), name, out, {})
			end
			for label, old in pairs(before.watch) do
				diff(old, opts.watch[label], label, out, {})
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
