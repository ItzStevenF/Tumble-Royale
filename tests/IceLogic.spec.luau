--[[ Tests for src/shared/IceLogic ]]

local IceLogic = require("../src/shared/IceLogic")

local function lcg(seed: number)
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local function grid(n: number, step: number)
	local slabs = {}
	local first = -(n - 1) / 2 * step
	for r = 1, n do
		for c = 1, n do
			table.insert(slabs, { x = first + (c - 1) * step, z = first + (r - 1) * step, alive = true })
		end
	end
	return slabs
end

return function(T)
	T.test("waves speed up and then hold", function()
		T.eq(IceLogic.waveInterval(0, 7, 3, 60), 7)
		T.near(IceLogic.waveInterval(30, 7, 3, 60), 5, 1e-9)
		T.eq(IceLogic.waveInterval(200, 7, 3, 60), 3)
	end)

	T.test("distance to a line", function()
		T.near(IceLogic.distanceToLine(0, 5, 0, 0, 0), 5, 1e-9) -- line along X
		T.near(IceLogic.distanceToLine(5, 0, 0, 0, math.pi / 2), 5, 1e-9) -- along Z
		T.near(IceLogic.distanceToLine(3, 3, 0, 0, math.pi / 4), 0, 1e-9)
	end)

	T.test("hits only live slabs near the line", function()
		local slabs = grid(5, 8)
		local hit = IceLogic.hits(slabs, 0, 0, 0, 2) -- the middle row
		T.eq(#hit, 5)
		slabs[hit[1]].alive = false
		T.eq(#IceLogic.hits(slabs, 0, 0, 0, 2), 4)
	end)

	T.test("pickCrack never breaks too much", function()
		local rand = lcg(3)
		local slabs = grid(9, 8)
		local total = #slabs
		for _ = 1, 30 do
			local alive = 0
			for _, slab in slabs do
				if slab.alive then
					alive += 1
				end
			end
			local hit = IceLogic.pickCrack(slabs, 30, 4, 0.25, rand)
			if hit then
				T.expect(#hit <= math.max(1, math.floor(alive * 0.25)), "crack too big")
				for _, i in hit do
					T.expect(slabs[i].alive, "hit a dead slab")
					slabs[i].alive = false
				end
			end
		end
		local left = 0
		for _, slab in slabs do
			if slab.alive then
				left += 1
			end
		end
		T.expect(left < total, "nothing ever broke")
		for _, slab in slabs do
			slab.alive = false
		end
		T.eq(IceLogic.pickCrack(slabs, 30, 4, 0.25, rand), nil)
	end)
end
