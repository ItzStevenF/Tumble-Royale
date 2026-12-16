--[[ Tests for src/shared/BombLogic ]]

local BombLogic = require("../src/shared/BombLogic")

local function lcg(seed: number)
	local s = seed
	return function()
		s = (s * 1103515245 + 12345) % 2147483648
		return s / 2147483648
	end
end

return function(T)
	T.test("bombCount knocks out the right number but never more than half", function()
		T.eq(BombLogic.bombCount(24, 16), 8)
		T.eq(BombLogic.bombCount(16, 10), 6)
		T.eq(BombLogic.bombCount(10, 5), 5)
		T.eq(BombLogic.bombCount(10, 2), 5) -- capped at half
		T.eq(BombLogic.bombCount(5, 5), 1) -- always at least one
		T.eq(BombLogic.bombCount(1, 1), 0) -- solo: nobody to pass to
	end)

	T.test("passing needs a short hold and blocks instant pass-backs", function()
		T.expect(not BombLogic.canGive(10.3, 10), "too soon after receiving")
		T.expect(BombLogic.canGive(10.7, 10), "held long enough")
		T.expect(BombLogic.canTake(5, nil), "never had one")
		T.expect(not BombLogic.canTake(11, 10), "just passed one")
		T.expect(BombLogic.canTake(11.6, 10), "long enough ago")
	end)

	T.test("closest picks the nearest within range and height", function()
		local from = Vector3.new(0, 0, 0)
		local candidates = {
			{ key = "far", pos = Vector3.new(6, 0, 0) },
			{ key = "near", pos = Vector3.new(2, 0, 2) },
			{ key = "above", pos = Vector3.new(1, 8, 0) },
		}
		T.eq(BombLogic.closest(from, candidates, 4.5), "near")
		T.eq(BombLogic.closest(from, { candidates[1], candidates[3] }, 4.5), nil)
	end)

	T.test("blinkPeriod gets faster as time runs out", function()
		T.expect(BombLogic.blinkPeriod(30) > BombLogic.blinkPeriod(15), "30 vs 15")
		T.expect(BombLogic.blinkPeriod(15) > BombLogic.blinkPeriod(8), "15 vs 8")
		T.expect(BombLogic.blinkPeriod(8) > BombLogic.blinkPeriod(2), "8 vs 2")
	end)

	T.test("pickChase: good bots usually take the nearest target", function()
		local me = Vector3.new(0, 0, 0)
		local targets = { Vector3.new(20, 0, 0), Vector3.new(3, 0, 0), Vector3.new(0, 0, 15) }
		local rand = lcg(7)
		local goodNearest, weakNearest = 0, 0
		for _ = 1, 400 do
			if BombLogic.pickChase(me, targets, { skill = 0.95 }, rand) == 2 then
				goodNearest += 1
			end
			if BombLogic.pickChase(me, targets, { skill = 0.05 }, rand) == 2 then
				weakNearest += 1
			end
		end
		T.expect(goodNearest > weakNearest, "good " .. goodNearest .. " weak " .. weakNearest)
		T.eq(BombLogic.pickChase(me, {}, { skill = 1 }, rand), nil)
	end)

	T.test("fleePoint runs away and stays inside the arena", function()
		local center = Vector3.new(0, 0, 0)
		local me = Vector3.new(0, 0, 0)
		local p = BombLogic.fleePoint(me, { Vector3.new(-3, 0, 0) }, center, 30, 6)
		T.expect(p.X > 4, "ran away along +X, got " .. tostring(p))
		-- Near the edge with the threat behind: slide along the wall instead.
		local edge = Vector3.new(28, 0, 0)
		local q = BombLogic.fleePoint(edge, { Vector3.new(24, 0, 0) }, center, 30, 6)
		T.expect(Vector3.new(q.X, 0, q.Z).Magnitude <= 30.01, "stayed inside, got " .. tostring(q))
		T.expect(math.abs(q.Z) > 3, "slid sideways, got " .. tostring(q))
	end)
end
