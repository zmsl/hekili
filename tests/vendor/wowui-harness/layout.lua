-- wowui/layout.lua: layout checks over rects ({ left, top, width, height }, y down: W.rect or W.solved). Pure.
local L = {}

--- Rows stacked in one column: the same left and right edges (within `tol`), and the same gap between each row's
--- bottom and the next row's top (rows of different heights keep one rhythm). Returns true, or false and why.
function L.RowsAligned(rects, tol)
	tol = tol or 0 -- exact by default (owner: spacing down to the pixel); a tolerance is the caller's choice
	if #rects < 2 then
		return true
	end
	local a = rects[1]
	local gap = rects[2].top - (a.top + a.height)
	for i, r in ipairs(rects) do
		if math.abs(r.left - a.left) > tol then
			return false, ("row %d left %.1f, row 1 left %.1f"):format(i, r.left, a.left)
		end
		if math.abs((r.left + r.width) - (a.left + a.width)) > tol then
			return false, ("row %d right edge %.1f, row 1 %.1f"):format(i, r.left + r.width, a.left + a.width)
		end
		if i > 1 then
			local p = rects[i - 1]
			local g = r.top - (p.top + p.height)
			if math.abs(g - gap) > tol then
				return false, ("gap above row %d is %.1f, above row 2 %.1f"):format(i, g, gap)
			end
		end
	end
	return true
end

--- A grid of rows (a kit card's columns): rects grouped into columns by left edge; each column passes RowsAligned,
--- and every column's rows start at the same tops (row i of each column level with row i of the first).
function L.GridAligned(rects, tol)
	tol = tol or 0
	local cols, byLeft = {}, {}
	for _, r in ipairs(rects) do
		local key = math.floor(r.left + 0.5)
		if not byLeft[key] then
			byLeft[key] = {}
			cols[#cols + 1] = byLeft[key]
		end
		local c = byLeft[key]
		c[#c + 1] = r
	end
	for ci, c in ipairs(cols) do
		table.sort(c, function(a, b)
			return a.top < b.top
		end)
		local ok, why = L.RowsAligned(c, tol)
		if not ok then
			return false, ("column %d: %s"):format(ci, why)
		end
		for i, r in ipairs(c) do
			local first = cols[1][i]
			if first and math.abs(r.top - first.top) > tol then
				return false, ("column %d row %d top %.1f, column 1 row %d top %.1f"):format(ci, i, r.top, i, first.top)
			end
		end
	end
	return true
end

return L
