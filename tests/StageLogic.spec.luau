--[[ Tests for src/shared/StageLogic ]]

local StageLogic = require("../src/shared/StageLogic")

local function lcg(seed: number)
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local RINGS = {
	{ inner = 6, outer = 14, slices = 8 },
	{ inner = 14, outer = 22, slices = 12 },
	{ inner = 22, outer = 30, slices = 16 },
}

return function(T)
	T.test("layout makes every slice of every ring, meeting at the outer edge", function()
		local tiles = StageLogic.layout(RINGS)
		T.eq(#tiles, 8 + 12 + 16)
		local first = tiles[1]
		T.eq(first.ring, 1)
		T.near(first.radius, 10, 1e-9)
		T.near(first.depth, 8, 1e-9)
		-- Width is the chord at the outer edge: neighbours touch there.
		T.near(first.width, 2 * 14 * math.sin(math.pi / 8), 1e-9)
		T.near(math.sqrt(first.x * first.x + first.z * first.z), 10, 1e-9)
		-- Odd rings are turned half a slice; even rings start at angle 0.
		T.near(first.angle, math.pi / 8, 1e-9)
		T.near(tiles[9].angle, 0, 1e-9)
	end)

	T.test("angle gaps wrap around the circle", function()
		T.near(StageLogic.angleGap(0.1, math.pi * 2 - 0.1), 0.2, 1e-9)
		T.near(StageLogic.angleGap(0, math.pi), math.pi, 1e-9)
		T.near(StageLogic.angleGap(-0.5, 0.5), 1, 1e-9)
	end)

	T.test("a wedge takes live tiles near its angle only", function()
		local tiles = StageLogic.layout(RINGS)
		local hit = StageLogic.wedgeHits(tiles, 0, math.rad(20))
		T.expect(#hit > 0, "wedge hits something")
		for _, i in hit do
			T.expect(StageLogic.angleGap(tiles[i].angle, 0) <= math.rad(20), "inside the wedge")
		end
		for _, i in hit do
			tiles[i].alive = false
		end
		T.eq(#StageLogic.wedgeHits(tiles, 0, math.rad(20)), 0)
	end)

	T.test("blackouts never take more than the allowed share", function()
		local rand = lcg(7)
		local tiles = StageLogic.layout(RINGS)
		for _ = 1, 30 do
			local alive = 0
			for _, t in tiles do
				if t.alive then
					alive += 1
				end
			end
			local hit = StageLogic.pickBlackout(tiles, math.rad(25), 0.25, rand)
			if not hit then
				break
			end
			T.expect(#hit <= math.max(1, math.floor(alive * 0.25)), "within share")
			for _, i in hit do
				T.expect(tiles[i].alive, "only live tiles")
				tiles[i].alive = false
			end
		end
		T.eq(StageLogic.pickBlackout(StageLogic.layout({}), 1, 0.5, rand), nil)
	end)

	T.test("curtain calls take the outermost ring left", function()
		local tiles = StageLogic.layout(RINGS)
		T.eq(StageLogic.outermostRing(tiles), 3)
		for _, i in StageLogic.ringTiles(tiles, 3) do
			tiles[i].alive = false
		end
		T.eq(StageLogic.outermostRing(tiles), 2)
		T.eq(#StageLogic.ringTiles(tiles, 2), 12)
		T.eq(StageLogic.curtainsDue(10, { 45, 80 }), 0)
		T.eq(StageLogic.curtainsDue(50, { 45, 80 }), 1)
		T.eq(StageLogic.curtainsDue(90, { 45, 80 }), 2)
	end)

	T.test("blackouts speed up then hold", function()
		T.eq(StageLogic.interval(0, 6, 2.5, 70), 6)
		T.near(StageLogic.interval(35, 6, 2.5, 70), 4.25, 1e-9)
		T.eq(StageLogic.interval(500, 6, 2.5, 70), 2.5)
	end)
end
