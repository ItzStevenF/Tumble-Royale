--[[ Tests for src/shared/CollectLogic ]]

local CollectLogic = require("../src/shared/CollectLogic")

local function lcg(seed: number)
	local s = seed
	return function()
		s = (s * 1103515245 + 12345) % 2147483648
		return s / 2147483648
	end
end

return function(T)
	T.test("pickSpot only picks free spots and avoids the last one when it can", function()
		local rand = lcg(3)
		local busy = { [1] = true, [2] = true, [4] = true }
		for _ = 1, 100 do
			local pick = CollectLogic.pickSpot(5, busy, 3, rand)
			T.eq(pick, 5)
		end
		-- Only the avoided spot is free: take it anyway.
		T.eq(CollectLogic.pickSpot(3, { [1] = true, [2] = true }, 3, rand), 3)
		T.eq(CollectLogic.pickSpot(2, { [1] = true, [2] = true }, nil, rand), nil)
	end)

	T.test("inReach checks the flat circle and the height band", function()
		T.expect(CollectLogic.inReach(Vector3.new(2, 1, 2)), "close")
		T.expect(not CollectLogic.inReach(Vector3.new(3, 0, 3)), "too far")
		T.expect(not CollectLogic.inReach(Vector3.new(0, 7, 0)), "too high")
	end)

	T.test("fill ranks by items and skips players with none", function()
		local out = CollectLogic.fill({
			{ key = "a", score = 2 },
			{ key = "b", score = 5 },
			{ key = "c", score = 0 },
			{ key = "d", score = 2 },
		}, 3)
		T.eq(#out, 3)
		T.eq(out[1], "b")
		T.eq(out[2], "a") -- tie with d: earlier entry first
		T.eq(out[3], "d")
		T.eq(#CollectLogic.fill({ { key = "z", score = 0 } }, 2), 0)
	end)

	T.test("pickItem ignores items out of walking reach and prefers near ones when skilled", function()
		local me = Vector3.new(0, 3, 0)
		local items = { Vector3.new(20, 3, 0), Vector3.new(2, 12, 0), Vector3.new(4, 3, 0) }
		local rand = lcg(11)
		local good, weak = 0, 0
		for _ = 1, 400 do
			local g = CollectLogic.pickItem(me, items, 3, { skill = 0.95 }, rand)
			local w = CollectLogic.pickItem(me, items, 3, { skill = 0.05 }, rand)
			T.expect(g ~= 2 and w ~= 2, "picked an item on a high platform")
			if g == 3 then
				good += 1
			end
			if w == 3 then
				weak += 1
			end
		end
		T.expect(good > weak, "good " .. good .. " weak " .. weak)
		T.eq(CollectLogic.pickItem(me, { Vector3.new(0, 20, 0) }, 3, { skill = 1 }, rand), nil)
	end)
end
