local StatueLogic = require("../src/shared/StatueLogic")

local function lcg(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

return function(T)
	T.test("cycles go -> warn -> stop -> go", function()
		local rand = lcg(1)
		local phase: any = "go"
		local seen = {}
		for _ = 1, 6 do
			local duration
			phase, duration = StatueLogic.nextPhase(phase, rand)
			table.insert(seen, phase)
			T.expect(duration > 0, "duration is positive")
		end
		T.eq(table.concat(seen, ","), "warn,stop,go,warn,stop,go")
	end)

	T.test("amber always lasts WARN seconds", function()
		local _, duration = StatueLogic.nextPhase("go", lcg(2))
		T.eq(duration, StatueLogic.WARN)
	end)

	T.test("durations stay in their ranges", function()
		local rand = lcg(3)
		for _ = 1, 200 do
			local _, red = StatueLogic.nextPhase("warn", rand)
			T.expect(red >= 2 and red <= 3.5, "red 2..3.5")
			local _, green = StatueLogic.nextPhase("stop", rand)
			T.expect(green >= 1.5 and green <= 5, "green 1.5..5")
			local first = StatueLogic.firstGo(rand)
			T.expect(first >= 3.5 and first <= 5.5, "first green 3.5..5.5")
		end
	end)

	T.test("moving after the grace is caught", function()
		T.expect(StatueLogic.isCaught(10, StatueLogic.GRACE + 0.01), "running in red")
	end)

	T.test("moving inside the grace is not caught", function()
		T.expect(not StatueLogic.isCaught(20, StatueLogic.GRACE - 0.05), "still stopping")
	end)

	T.test("standing still or drifting slowly is fine", function()
		T.expect(not StatueLogic.isCaught(0, 2), "still")
		T.expect(not StatueLogic.isCaught(StatueLogic.MOVE_LIMIT, 2), "at the limit")
	end)

	T.test("immune players are never caught", function()
		T.expect(not StatueLogic.isCaught(30, 2, true), "immune")
	end)

	T.test("a missed amber makes a bot stop after red has started", function()
		local late = StatueLogic.botReaction("warn", nil)
		T.expect(late > StatueLogic.WARN + StatueLogic.GRACE, "late enough to be caught")
		T.eq(StatueLogic.botReaction("warn", 0.3), 0.3)
		T.eq(StatueLogic.botReaction("go", nil), 0.5)
	end)
end
