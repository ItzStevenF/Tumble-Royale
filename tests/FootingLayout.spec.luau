--[[ Tests for src/shared/FootingLayout ]]

local FootingLayout = require("../src/shared/FootingLayout")

local function lcg(seed: number)
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

return function(T)
	T.test("every layout can be crossed", function()
		for seed = 1, 200 do
			local safe = FootingLayout.make(7, 5, seed % 3, lcg(seed))
			T.expect(FootingLayout.passable(safe, 1), "no way across for seed " .. seed)
		end
	end)

	T.test("the path moves at most one column per row", function()
		for seed = 1, 50 do
			local safe, path = FootingLayout.make(6, 5, 1, lcg(seed))
			for r = 1, 6 do
				T.expect(safe[r][path[r]], "path pad not safe")
				if r > 1 then
					T.expect(math.abs(path[r] - path[r - 1]) <= 1, "path jumped too far")
				end
			end
		end
	end)

	T.test("each row has the path pad plus the decoys", function()
		local safe = FootingLayout.make(10, 5, 2, lcg(7))
		for r = 1, 10 do
			local count = 0
			for c = 1, 5 do
				if safe[r][c] then
					count += 1
				end
			end
			T.eq(count, 3)
		end
		-- More decoys than room: the whole row is safe, no error.
		local full = FootingLayout.make(3, 3, 9, lcg(3))
		T.expect(full[2][1] and full[2][2] and full[2][3], "row should be full")
	end)

	T.test("passable spots a dead end", function()
		local safe = {
			{ true, false, false, false, false },
			{ false, false, false, true, false },
		}
		T.expect(not FootingLayout.passable(safe, 1), "far jump should fail")
		T.expect(FootingLayout.passable(safe, 3), "wide reach should pass")
	end)
end
