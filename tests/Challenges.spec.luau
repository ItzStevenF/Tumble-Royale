--[[ Tests for src/shared/Challenges ]]

local Challenges = require("../src/shared/Challenges")

local MONDAY = 1765756800 -- 2025-12-15 00:00 UTC, a Monday

return function(T)
	T.test("picks are the same for the same day and change by day", function()
		local a = Challenges.daily(MONDAY + 100)
		local b = Challenges.daily(MONDAY + 80000)
		T.eq(#a, Challenges.DailyCount)
		for i = 1, #a do
			T.eq(a[i].id, b[i].id)
		end
		local differs = false
		for day = 1, 6 do
			local other = Challenges.daily(MONDAY + day * 86400)
			for i = 1, #a do
				if other[i].id ~= a[i].id then
					differs = true
				end
			end
		end
		T.expect(differs, "daily picks never changed over a week")
	end)

	T.test("weeks start on Monday", function()
		T.eq(Challenges.weekKey(MONDAY), Challenges.weekKey(MONDAY + 6 * 86400 + 86399))
		T.expect(Challenges.weekKey(MONDAY - 1) ~= Challenges.weekKey(MONDAY))
	end)

	T.test("recording counts toward active challenges and caps at the goal", function()
		local state = Challenges.record(nil, { matches = 50, roundsQualified = 50, raceQualified = 50, survivalQualified = 50, topHalf = 50, finals = 50, wins = 50 }, MONDAY)
		for _, entry in Challenges.view(state, MONDAY) do
			T.eq(entry.progress, entry.goal, entry.id)
		end
	end)

	T.test("claim works once, only when finished", function()
		local now = MONDAY + 3600
		local state = Challenges.refresh(nil, now)
		local first = Challenges.daily(now)[1]
		local def, reason = Challenges.claim(state, first.id, now)
		T.eq(def, nil)
		T.eq(reason, "Not finished yet.")
		state.daily.progress[first.id] = first.goal
		def = Challenges.claim(state, first.id, now)
		T.eq(def and def.id, first.id)
		local again, why = Challenges.claim(state, first.id, now)
		T.eq(again, nil)
		T.eq(why, "Already claimed.")
	end)

	T.test("a new day resets daily progress but keeps the week", function()
		local state = Challenges.record(nil, { matches = 1, roundsQualified = 1 }, MONDAY)
		local weekBefore = state.weekly
		state = Challenges.refresh(state, MONDAY + 86400)
		T.eq(next(state.daily.progress), nil)
		T.eq(state.weekly, weekBefore)
	end)
end
