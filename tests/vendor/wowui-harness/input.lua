-- wowui/input.lua: input drivers and the topmost rule. Pure: it reads the frames area's raw fields (__scripts,
-- __values, __parent, __mouse, __kind). target/Click/DrawOrder/Topmost/ClickThrough are COPIED from tbc-new
-- addon/test/ui_harness.lua (MIT, written by zmsl alone), modifier keys left out; Fire, Under and ClickAt are new.
local H = {}

local function fire(frame, script, ...)
	local fn = frame and rawget(frame, "__scripts") and frame.__scripts[script]
	if not fn then
		return false
	end
	fn(frame, ...)
	return true
end
H.Fire = fire

-- A widget or the frame itself. rawget, never a field read through the metatable: on a strict
-- fake an unknown field is an error, and every fake frame carries __kind.
local function target(x)
	if type(x) == "table" and rawget(x, "__kind") == nil then
		return rawget(x, "frame") or rawget(x, "box") or x
	end
	return x
end
H.Target = target

function H.Click(frame, button)
	frame = frame and target(frame)
	button = button or "LeftButton"
	if frame.__scripts.OnClick then
		fire(frame, "OnClick", button)
		return true
	end
	local any = fire(frame, "OnMouseDown", button)
	return fire(frame, "OnMouseUp", button) or any
end
--
-- The client delivers a click to the TOPMOST mouse-enabled frame under the cursor, and
-- "topmost" is (frame strata, then frame level) -- not creation order, and not the parent
-- chain. That is the rule a full-screen click-catcher broke: it was on FULLSCREEN, which is
-- ABOVE DIALOG, so it covered the dropdown list it exists to dismiss and ate every click on a
-- row. Nothing headless could see that, because H.Click fires a frame's OnClick directly.
--
-- So the harness models the rule itself. A frame's EFFECTIVE strata is its own if it set one
-- and its nearest ancestor's otherwise; its effective level is its own if it set one, and its
-- nearest ancestor-with-a-level plus one per generation otherwise -- which is what the client
-- does for a child that never asked.
------------------------------------------------------------------------------------------

H.STRATA_RANK = {
	BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4,
	DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8,
}

-- The (strata rank, level) pair the client would sort this frame by.
function H.DrawOrder(object)
	object = object and target(object)
	local strata, level, depth = nil, nil, 0
	local node = object
	while node ~= nil do
		local values = rawget(node, "__values")
		if strata == nil and values ~= nil and values.strata ~= nil then
			strata = values.strata
		end
		if level == nil and values ~= nil and values.level ~= nil then
			level = values.level + depth
		end
		if strata ~= nil and level ~= nil then
			break
		end
		depth = depth + 1
		node = rawget(node, "__parent")
	end
	return H.STRATA_RANK[strata or "MEDIUM"] or 3, level or depth, strata or "MEDIUM"
end

-- Which of `candidates` the client would hand the click to. Candidates are the frames a test
-- knows are under the point; a frame that is hidden, or has no OnClick and no mouse handler,
-- is not a candidate at all.
function H.Topmost(candidates)
	local best, bestStrata, bestLevel
	for i = 1, #candidates do
		local frame = candidates[i] and target(candidates[i])
		if frame ~= nil and frame:IsShown() then
			local strata, level = H.DrawOrder(frame)
			if best == nil or strata > bestStrata or (strata == bestStrata and level >= bestLevel) then
				best, bestStrata, bestLevel = frame, strata, level
			end
		end
	end
	return best, bestStrata, bestLevel
end

-- Click the way the client would: resolve the stack first, then fire. Returns the frame that
-- actually got it, so a test can assert on WHO was clicked as well as on what happened.
function H.ClickThrough(candidates, button, mods)
	local winner = H.Topmost(candidates)
	if winner == nil then
		return nil
	end
	H.Click(winner, button, mods)
	return winner
end

--- Every shown, mouse-enabled frame whose solved rect holds the point (x right, y DOWN from the screen's top-left, the
--- solver's space), in `frames` order; `rect(object)` is the frames area's W.solved. A point outside a clipping
--- ancestor (a ScrollFrame around its scroll child, a frame with SetClipsChildren) misses: the client hit-tests only
--- what it draws.
local function clippedOut(f, rect, x, y)
	local node, child = rawget(f, "__parent"), f
	while node do
		if rawget(node, "__clips") or rawget(node, "__scrollChild") == child then
			local c = rect(node)
			if not c.root and not (x >= c.left and x < c.left + c.width and y >= c.top and y < c.top + c.height) then
				return true
			end
		end
		node, child = rawget(node, "__parent"), node
	end
	return false
end

function H.Under(frames, rect, x, y)
	local out = {}
	for _, f in ipairs(frames) do
		local kind = rawget(f, "__kind")
		if kind ~= "FontString" and kind ~= "Texture" and rawget(f, "__mouse") and f:IsVisible() then
			local r = rect(f)
			if not r.failed and r.widthKnown and r.heightKnown then
				if x >= r.left and x < r.left + r.width and y >= r.top and y < r.top + r.height
					and not clippedOut(f, rect, x, y) then
					out[#out + 1] = f
				end
			end
		end
	end
	return out
end

--- The client's click: the topmost frame under the point (strata, then level; a later frame wins a tie) gets it.
function H.ClickAt(frames, rect, x, y, button)
	return H.ClickThrough(H.Under(frames, rect, x, y), button)
end

return H
