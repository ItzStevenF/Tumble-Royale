--!strict
--[[
	Progression
	===========
	Pure maths for XP, levels and match rewards. The server
	(Services/ProgressionService) calls these; the client uses levelInfo
	to draw the XP bar. Unit tested in tests/Progression.spec.luau.

	XP needed to go from level L to L+1 grows slowly:
	  100 + 25 * (L - 1)   ->  100, 125, 150, ...
]]

local Progression = {}

Progression.MaxLevel = 100

-- What a match pays out. Tune here.
Progression.Rewards = {
	Participate = { xp = 20, coins = 5 }, -- played a match
	QualifyRound = { xp = 30, coins = 10 }, -- each round you got through
	ReachFinal = { xp = 40, coins = 15 },
	WinMatch = { xp = 200, coins = 100 },
	PlacementXpPerPlayer = 2, -- per player you finished above
	PlacementXpCap = 50,
}

function Progression.xpToNext(level: number): number
	return 100 + 25 * (math.max(level, 1) - 1)
end

export type LevelInfo = { level: number, into: number, needed: number }

-- Level from total XP earned: level, XP into this level, XP needed for it.
function Progression.levelInfo(totalXp: number): LevelInfo
	local level = 1
	local remaining = math.max(math.floor(totalXp), 0)
	while level < Progression.MaxLevel do
		local need = Progression.xpToNext(level)
		if remaining < need then
			return { level = level, into = remaining, needed = need }
		end
		remaining -= need
		level += 1
	end
	return { level = Progression.MaxLevel, into = 0, needed = 0 }
end

export type MatchSummary = {
	roundsQualified: number,
	reachedFinal: boolean,
	won: boolean,
	place: number, -- 1 = champion, 0 = unknown
	size: number, -- players who started
}

export type Reward = { xp: number, coins: number, lines: { string } }

-- What one player earns from one match.
function Progression.matchRewards(s: MatchSummary): Reward
	local R = Progression.Rewards
	local xp, coins = R.Participate.xp, R.Participate.coins
	local lines = { string.format("Played a match: +%d XP", R.Participate.xp) }
	if s.roundsQualified > 0 then
		xp += R.QualifyRound.xp * s.roundsQualified
		coins += R.QualifyRound.coins * s.roundsQualified
		table.insert(lines, string.format("%d round(s) survived: +%d XP", s.roundsQualified, R.QualifyRound.xp * s.roundsQualified))
	end
	if s.reachedFinal then
		xp += R.ReachFinal.xp
		coins += R.ReachFinal.coins
		table.insert(lines, string.format("Reached the final: +%d XP", R.ReachFinal.xp))
	end
	if s.won then
		xp += R.WinMatch.xp
		coins += R.WinMatch.coins
		table.insert(lines, string.format("Won the crown: +%d XP", R.WinMatch.xp))
	end
	if s.place > 0 and s.size > s.place then
		local bonus = math.min((s.size - s.place) * R.PlacementXpPerPlayer, R.PlacementXpCap)
		if bonus > 0 then
			xp += bonus
			table.insert(lines, string.format("Placement bonus: +%d XP", bonus))
		end
	end
	return { xp = xp, coins = coins, lines = lines }
end

return Progression
