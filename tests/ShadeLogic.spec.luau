--[[ Tests for src/shared/ShadeLogic ]]

local ShadeLogic = require("../src/shared/ShadeLogic")

local function lcg(seed: number)
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local function counts(dealt: { number }): { [number]: number }
	local out = {}
	for _, c in dealt do
		out[c] = (out[c] or 0) + 1
	end
	return out
end

return function(T)
	T.test("more colours come into play as calls go on", function()
		T.eq(ShadeLogic.colorsFor(1), 3)
		T.eq(ShadeLogic.colorsFor(2), 3)
		T.eq(ShadeLogic.colorsFor(3), 4)
		T.eq(ShadeLogic.colorsFor(7), 6)
		T.eq(ShadeLogic.colorsFor(50), #ShadeLogic.Shades)
	end)

	T.test("calls get quicker but never below the floor", function()
		T.eq(ShadeLogic.showTime(1, 5, 2.5, 0.4), 5)
		T.near(ShadeLogic.showTime(3, 5, 2.5, 0.4), 4.2, 1e-9)
		T.eq(ShadeLogic.showTime(30, 5, 2.5, 0.4), 2.5)
	end)

	T.test("every colour in play gets its minimum share", function()
		local rand = lcg(3)
		for _ = 1, 20 do
			local dealt = ShadeLogic.deal(64, 5, 4, rand)
			T.eq(#dealt, 64)
			local n = counts(dealt)
			for c = 1, 5 do
				T.expect((n[c] or 0) >= 4, "colour " .. c .. " has at least 4 tiles")
			end
			for c in n do
				T.expect(c >= 1 and c <= 5, "only colours in play")
			end
		end
		-- Fewer tiles than colours times minimum: shares shrink to fit.
		T.eq(#ShadeLogic.deal(6, 4, 4, rand), 6)
	end)

	T.test("the call is on the floor and differs from the last one", function()
		local rand = lcg(11)
		local dealt = { 1, 2, 2, 3 }
		for _ = 1, 30 do
			local c = ShadeLogic.pickCall(dealt, 3, 2, rand)
			T.expect(c == 1 or c == 3, "not the last call")
		end
		-- Only one colour left on the floor: it is called even if repeated.
		T.eq(ShadeLogic.pickCall({ 2, 2 }, 3, 2, rand), 2)
	end)

	T.test("every tile not of the called colour drops", function()
		local dropping = ShadeLogic.dropping({ 1, 2, 1, 3 }, 1)
		T.eq(#dropping, 2)
		T.eq(dropping[1], 2)
		T.eq(dropping[2], 4)
	end)
end
