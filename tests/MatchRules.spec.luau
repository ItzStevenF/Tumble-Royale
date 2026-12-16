--[[ Tests for src/shared/MatchRules ]]

local MatchRules = require("../src/shared/MatchRules")

local RATIOS = { 16 / 24, 10 / 16, 5 / 10 }

local function counts(plan): string
	local parts = {}
	for _, round in plan do
		table.insert(parts, tostring(round.players) .. ">" .. tostring(round.qualify))
	end
	return table.concat(parts, " ")
end

return function(T)
	T.test("24 players follow the owner's plan 24>16>10>5>1", function()
		local plan = MatchRules.plan(24, RATIOS)
		T.eq(counts(plan), "24>16 16>10 10>5 5>1")
		T.expect(plan[#plan].isFinal, "last round is the final")
		T.expect(not plan[1].isFinal, "first round is not the final")
	end)

	T.test("12 players scale down", function()
		T.eq(counts(MatchRules.plan(12, RATIOS)), "12>8 8>5 5>3 3>1")
	end)

	T.test("small lobbies go quickly to the final", function()
		T.eq(counts(MatchRules.plan(2, RATIOS)), "2>1")
		T.eq(counts(MatchRules.plan(3, RATIOS)), "3>1")
		T.eq(counts(MatchRules.plan(4, RATIOS)), "4>3 3>1")
		T.eq(counts(MatchRules.plan(6, RATIOS)), "6>4 4>3 3>1")
	end)

	T.test("every round eliminates someone and keeps two or more", function()
		for n = 2, 40 do
			local plan = MatchRules.plan(n, RATIOS)
			for i, round in plan do
				T.expect(round.qualify < round.players, "n=" .. n .. " round " .. i .. " eliminates someone")
				if not round.isFinal then
					T.expect(round.qualify >= 2, "n=" .. n .. " non-final keeps 2+")
					T.eq(plan[i + 1].players, round.qualify, "next round starts with the qualifiers")
				end
			end
			T.expect(plan[#plan].isFinal and plan[#plan].qualify == 1, "n=" .. n .. " ends in a final")
		end
	end)

	T.test("solo test plays the configured number of rounds", function()
		local plan = MatchRules.plan(1, RATIOS, 3)
		T.eq(#plan, 3)
		T.expect(plan[3].isFinal and not plan[1].isFinal)
		T.eq(#MatchRules.plan(0, RATIOS), 0)
	end)

	T.test("targetFor adapts when players leave", function()
		local round = { players = 16, qualify = 10, isFinal = false }
		T.eq(MatchRules.targetFor(round, 16), 10)
		T.eq(MatchRules.targetFor(round, 8), 7) -- still eliminates one
		T.eq(MatchRules.targetFor(round, 1), 1)
		T.eq(MatchRules.targetFor({ players = 5, qualify = 1, isFinal = true }, 3), 1)
		T.eq(MatchRules.targetFor(round, 0), 0)
	end)

	T.test("ordinals", function()
		T.eq(MatchRules.ordinal(1), "1st")
		T.eq(MatchRules.ordinal(2), "2nd")
		T.eq(MatchRules.ordinal(3), "3rd")
		T.eq(MatchRules.ordinal(4), "4th")
		T.eq(MatchRules.ordinal(11), "11th")
		T.eq(MatchRules.ordinal(12), "12th")
		T.eq(MatchRules.ordinal(22), "22nd")
		T.eq(MatchRules.ordinal(113), "113th")
	end)
end
