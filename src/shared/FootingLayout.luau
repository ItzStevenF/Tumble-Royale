--[[
	FootingLayout (shared, pure)
	============================
	Decides which stepping pads hold and which give way on False Footing.
	Pure maths so it can be unit-tested (tests/FootingLayout.spec.luau).

	The grid is `rows` rows of `cols` pads. One safe path always runs from
	the first row to the last, moving at most one column sideways per row,
	so every round can be finished. A few extra safe pads per row are
	sprinkled in as decoys that lead nowhere special.

	The result lives only on the server (the map's start hook keeps it in a
	local table), so nothing that reaches a client reveals the safe pads.
]]

local FootingLayout = {}

export type Rand = () -> number -- 0 <= n < 1

local function randInt(rand: Rand, lo: number, hi: number): number
	return lo + math.floor(rand() * (hi - lo + 1))
end

-- Returns `safe[row][col] = true` for pads that hold, and the safe path's
-- column for each row. `extras` is how many decoy safe pads to add per row
-- (fewer if the row is too small).
function FootingLayout.make(rows: number, cols: number, extras: number, rand: Rand): ({ { boolean } }, { number })
	local safe: { { boolean } } = {}
	local path: { number } = {}
	local col = randInt(rand, 1, cols)
	for r = 1, rows do
		if r > 1 then
			col = math.clamp(col + randInt(rand, -1, 1), 1, cols)
		end
		path[r] = col
		local row = table.create(cols, false)
		row[col] = true
		-- Decoys: other columns, picked without repeats.
		local others = {}
		for c = 1, cols do
			if c ~= col then
				table.insert(others, c)
			end
		end
		for _ = 1, math.min(extras, #others) do
			local i = randInt(rand, 1, #others)
			row[others[i]] = true
			table.remove(others, i)
		end
		safe[r] = row
	end
	return safe, path
end

-- True if a contestant could hop from the first row to the last using only
-- safe pads, moving at most `reach` columns per row (used by tests).
function FootingLayout.passable(safe: { { boolean } }, reach: number): boolean
	local cols = #safe[1]
	local can = table.clone(safe[1])
	for r = 2, #safe do
		local nextCan = table.create(cols, false)
		for c = 1, cols do
			if safe[r][c] then
				for d = -reach, reach do
					if can[c + d] then
						nextCan[c] = true
						break
					end
				end
			end
		end
		can = nextCan
	end
	for c = 1, cols do
		if can[c] then
			return true
		end
	end
	return false
end

return FootingLayout
