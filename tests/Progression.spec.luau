--[[ Tests for src/shared/Progression ]]

local Progression = require("../src/shared/Progression")

return function(T)
	T.test("levels follow the XP curve", function()
		T.eq(Progression.levelInfo(0).level, 1)
		T.eq(Progression.levelInfo(99).level, 1)
		T.eq(Progression.levelInfo(100).level, 2)
		T.eq(Progression.levelInfo(100).into, 0)
		T.eq(Progression.levelInfo(100).needed, 125)
		T.eq(Progression.levelInfo(100 + 125 + 10).level, 3)
		T.eq(Progression.levelInfo(100 + 125 + 10).into, 10)
	end)

	T.test("negative or huge XP is safe", function()
		T.eq(Progression.levelInfo(-50).level, 1)
		T.eq(Progression.levelInfo(1e12).level, Progression.MaxLevel)
	end)

	T.test("a first-round knockout still earns something", function()
		local r = Progression.matchRewards({ roundsQualified = 0, reachedFinal = false, won = false, place = 24, size = 24 })
		T.eq(r.xp, Progression.Rewards.Participate.xp)
		T.eq(r.coins, Progression.Rewards.Participate.coins)
	end)

	T.test("winning pays the most and placement bonus is capped", function()
		local R = Progression.Rewards
		local win = Progression.matchRewards({ roundsQualified = 4, reachedFinal = true, won = true, place = 1, size = 60 })
		local expected = R.Participate.xp + 4 * R.QualifyRound.xp + R.ReachFinal.xp + R.WinMatch.xp + R.PlacementXpCap
		T.eq(win.xp, expected)
		local mid = Progression.matchRewards({ roundsQualified = 1, reachedFinal = false, won = false, place = 10, size = 24 })
		T.expect(win.xp > mid.xp and win.coins > mid.coins)
	end)
end
