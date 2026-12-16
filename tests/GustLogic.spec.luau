local GustLogic = require("../src/shared/GustLogic")

return function(T)
	local o = GustLogic.DEFAULT -- firstCalm 6, warn 2, blow 4, calm 3

	T.test("calm before the first warning", function()
		local state, index, strength = GustLogic.at(0, o)
		T.eq(state, "calm")
		T.eq(index, 0)
		T.eq(strength, 0)
		state = GustLogic.at(5.9, o)
		T.eq(state, "calm")
	end)

	T.test("warn, blow, calm, then the next gust", function()
		local state, index, strength = GustLogic.at(7, o)
		T.eq(state, "warn")
		T.eq(index, 1)
		T.eq(strength, 0, "no wind while warning")
		state, index, strength = GustLogic.at(9, o)
		T.eq(state, "blow")
		T.eq(index, 1)
		T.eq(strength, 6)
		state, index = GustLogic.at(13.5, o)
		T.eq(state, "calm")
		T.eq(index, 1)
		state, index = GustLogic.at(15, o)
		T.eq(state, "warn")
		T.eq(index, 2)
		state, index, strength = GustLogic.at(17.5, o)
		T.eq(state, "blow")
		T.eq(index, 2)
		T.near(strength, 7.2, 1e-9)
	end)

	T.test("strength stops at the max", function()
		T.eq(GustLogic.strength(100, o), 15)
		T.eq(GustLogic.strength(0, o), 0)
	end)

	T.test("directions never repeat back to back and use all 8", function()
		for seed = 0, 7 do
			local seen = {}
			local last = nil
			for i = 1, 8 do
				local d = GustLogic.direction(i, seed)
				T.near(d.Magnitude, 1, 1e-6)
				T.eq(d.Y, 0)
				local key = string.format("%.3f,%.3f", d.X, d.Z)
				T.expect(key ~= last, "no repeat in a row")
				seen[key] = true
				last = key
			end
			local count = 0
			for _ in seen do
				count += 1
			end
			T.eq(count, 8)
		end
	end)
end
