--[[ Tests for src/shared/CrownLogic ]]

local CrownLogic = require("../src/shared/CrownLogic")

return function(T)
	T.test("inZone checks the flat circle and the height band", function()
		T.expect(CrownLogic.inZone(Vector3.new(3, 2, 3), 6, 8), "inside")
		T.expect(not CrownLogic.inZone(Vector3.new(5, 2, 5), 6, 8), "outside the circle")
		T.expect(not CrownLogic.inZone(Vector3.new(0, 9, 0), 6, 8), "too high")
		T.expect(not CrownLogic.inZone(Vector3.new(0, -3, 0), 6, 8), "below the floor")
	end)

	T.test("a crowded zone fills at half speed", function()
		T.eq(CrownLogic.rate(0), 0)
		T.eq(CrownLogic.rate(1), 1)
		T.eq(CrownLogic.rate(CrownLogic.CROWD_LIMIT), 1)
		T.eq(CrownLogic.rate(CrownLogic.CROWD_LIMIT + 1), 0.5)
	end)

	T.test("nextSpot never repeats the current spot", function()
		local n = 0
		local rand = function()
			n = (n + 0.137) % 1
			return n
		end
		for _ = 1, 200 do
			local current = math.floor(rand() * 5) + 1
			local pick = CrownLogic.nextSpot(5, current, rand)
			T.expect(pick ~= current and pick >= 1 and pick <= 5, "bad pick " .. pick)
		end
		T.eq(CrownLogic.nextSpot(1, 1, rand), 1)
	end)

	T.test("fill ranks by crown time, keeps ties in order, skips zero", function()
		local entries = {
			{ key = "a", score = 4 },
			{ key = "b", score = 9 },
			{ key = "c", score = 4 },
			{ key = "d", score = 0 },
		}
		local out = CrownLogic.fill(entries, 3)
		T.eq(#out, 3)
		T.eq(out[1], "b")
		T.eq(out[2], "a")
		T.eq(out[3], "c")
		T.eq(#CrownLogic.fill(entries, 10), 3) -- "d" never qualifies
		T.eq(entries[1].key, "a") -- input left alone
		T.eq((entries[1] :: any)._order, nil)
	end)

	T.test("texts", function()
		T.eq(CrownLogic.counterText(3, 8), "CROWNED 3 / 8")
		T.eq(CrownLogic.hintText(7.25, 15), "Stand in the gold circle! Your crown time: 7.2 / 15 s")
	end)
end
