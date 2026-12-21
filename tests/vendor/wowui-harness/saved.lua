-- wowui/saved.lua: SavedVariables as the client keeps them across a reload (pure). Write(vars, names) turns the
-- named globals into the text of a SavedVariables file: raw table contents only (no metatables, so AceDB-style
-- defaults that live behind __index are not saved), string / number / boolean keys and values. Read(text) loads such
-- text in an empty environment and returns name -> value, fresh tables that share nothing with the old session.
-- Refused (an error, not silently dropped): functions, userdata, threads, frames and other non-data values, and a
-- table reached twice (the file would hold two copies, so the reload would not be the same graph). Keys are written
-- sorted, so the same data gives the same text.
local S = {}

local function literal(v, path)
	local t = type(v)
	if t == "string" then
		return ("%q"):format(v)
	end
	if t == "number" then
		assert(v == v and v ~= math.huge and v ~= -math.huge, "wowui saved: " .. path .. " is not a finite number")
		return v == math.floor(v) and ("%d"):format(v) or ("%.17g"):format(v)
	end
	if t == "boolean" then
		return tostring(v)
	end
	error(("wowui saved: %s is a %s, which a SavedVariables file cannot hold"):format(path, t), 0)
end

local ORDER = { boolean = 1, number = 2, string = 3 }
local function sortedKeys(t)
	local keys = {}
	for k in next, t do
		keys[#keys + 1] = k
	end
	table.sort(keys, function(a, b)
		local ta, tb = type(a), type(b)
		if ta ~= tb then
			return (ORDER[ta] or 9) < (ORDER[tb] or 9)
		end
		if ta == "boolean" then
			return not a and b
		end
		return a < b
	end)
	return keys
end

local function write(v, path, indent, out, seen)
	if type(v) ~= "table" then
		out[#out + 1] = literal(v, path)
		return
	end
	assert(rawget(v, "__stub") == nil, "wowui saved: " .. path .. " is a frame")
	assert(not seen[v], "wowui saved: " .. path .. " is a table already saved under " .. tostring(seen[v]))
	seen[v] = path
	out[#out + 1] = "{\n"
	for _, k in ipairs(sortedKeys(v)) do
		local kp = path .. "[" .. tostring(k) .. "]"
		out[#out + 1] = indent .. "\t[" .. literal(k, kp) .. "] = "
		write(rawget(v, k), kp, indent .. "\t", out, seen)
		out[#out + 1] = ",\n"
	end
	out[#out + 1] = indent .. "}"
end

--- The SavedVariables text for globals `names` of `vars` (a name whose value is nil is left out, as the client does).
function S.Write(vars, names)
	local out, seen = {}, {}
	for _, name in ipairs(names) do
		local v = rawget(vars, name)
		if v ~= nil then
			out[#out + 1] = "\n" .. name .. " = "
			write(v, name, "", out, seen)
			out[#out + 1] = "\n"
		end
	end
	return table.concat(out)
end

--- The globals a SavedVariables text sets, loaded with nothing else in reach.
function S.Read(text)
	local chunk = assert(loadstring(text, "=SavedVariables"))
	local env = {}
	setfenv(chunk, env)
	chunk()
	return env
end

return S
