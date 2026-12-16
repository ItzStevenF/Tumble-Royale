local MeteorLogic = require("../src/shared/MeteorLogic")

local function lcg(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

return function(T)
	T.test("waves come faster, but never faster than 1.4 s", function()
		T.expect(MeteorLogic.interval(0) > MeteorLogic.interval(30), "speeds up")
		T.eq(MeteorLogic.interval(500), 1.4)
	end)

	T.test("waves grow over time", function()
		T.eq(MeteorLogic.waveSize(0, 81), 1)
		T.eq(MeteorLogic.waveSize(30, 81), 3)
		T.eq(MeteorLogic.waveSize(60, 81), 5)
	end)

	T.test("waves always leave KEEP tiles", function()
		T.eq(MeteorLogic.waveSize(90, MeteorLogic.KEEP + 2), 2)
		T.eq(MeteorLogic.waveSize(90, MeteorLogic.KEEP), 0)
		T.eq(MeteorLogic.waveSize(90, 3), 0)
	end)

	T.test("pick returns distinct indices in range", function()
		local rand = lcg(7)
		for _ = 1, 50 do
			local got = MeteorLogic.pick(20, 6, rand)
			T.eq(#got, 6)
			local seen = {}
			for _, i in got do
				T.expect(i >= 1 and i <= 20, "in range")
				T.expect(not seen[i], "distinct")
				seen[i] = true
			end
		end
	end)

	T.test("pick never asks for more than there are", function()
		T.eq(#MeteorLogic.pick(3, 10, lcg(1)), 3)
		T.eq(#MeteorLogic.pick(0, 2, lcg(1)), 0)
	end)

	T.test("the meteor falls from 0 to 1 over the warning, speeding up", function()
		T.eq(MeteorLogic.fall(0), 0)
		T.eq(MeteorLogic.fall(MeteorLogic.WARN), 1)
		T.eq(MeteorLogic.fall(MeteorLogic.WARN * 2), 1)
		T.expect(MeteorLogic.fall(MeteorLogic.WARN / 2) < 0.5, "slow start")
	end)
end
