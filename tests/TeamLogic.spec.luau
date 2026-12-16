--[[ Tests for src/shared/TeamLogic ]]

local TeamLogic = require("../src/shared/TeamLogic")

return function(T)
	T.test("team count matches how many should go out", function()
		T.eq(TeamLogic.teamCount(24, 16), 3)
		T.eq(TeamLogic.teamCount(16, 8), 2)
		T.eq(TeamLogic.teamCount(12, 9), 4)
		T.eq(TeamLogic.teamCount(10, 2), 2) -- many out: still at least 2 teams
		T.eq(TeamLogic.teamCount(40, 39), 4) -- few out: at most 4 teams
		T.eq(TeamLogic.teamCount(3, 2), 3) -- never more teams than players
		T.eq(TeamLogic.teamCount(1, 1), 1)
	end)

	T.test("assign deals players evenly", function()
		local players = { "a", "b", "c", "d", "e", "f", "g" }
		local teamOf, members = TeamLogic.assign(players, 3)
		T.eq(#members, 3)
		T.eq(#members[1], 3)
		T.eq(#members[2], 2)
		T.eq(#members[3], 2)
		T.eq(teamOf.a, 1)
		T.eq(teamOf.b, 2)
		T.eq(teamOf.g, 1)
	end)

	T.test("shuffle keeps every item once", function()
		local list = { 1, 2, 3, 4, 5, 6 }
		local calls = 0
		local out = TeamLogic.shuffled(list, function(_lo, hi)
			calls += 1
			return hi -- no swaps
		end)
		T.eq(calls, 5)
		T.eq(table.concat(out, ","), "1,2,3,4,5,6")
		local swapped = TeamLogic.shuffled(list, function(lo, _hi)
			return lo
		end)
		local seen = {}
		for _, v in swapped do
			seen[v] = true
		end
		for i = 1, 6 do
			T.expect(seen[i], "item " .. i .. " missing")
		end
		T.eq(list[1], 1) -- original untouched
	end)

	T.test("rank, loser and ties", function()
		local scores = { 10, 30, 20 }
		local active = { [1] = true, [2] = true, [3] = true }
		T.eq(table.concat(TeamLogic.rank(scores, active), ","), "2,3,1")
		T.eq(TeamLogic.loser(scores, active), 1)
		-- Ties: lower team number ranks first, so the higher number loses.
		T.eq(TeamLogic.loser({ 5, 5 }, { [1] = true, [2] = true }), 2)
		-- A team with no players left is not ranked.
		T.eq(TeamLogic.loser(scores, { [2] = true, [3] = true }), 3)
		T.eq(TeamLogic.loser(scores, { [2] = true }), nil)
	end)

	T.test("counter text lists best team first", function()
		local text = TeamLogic.counterText({ 3, 9 }, { [1] = true, [2] = true })
		T.eq(text, "SKY 9  ·  CORAL 3")
	end)
end
