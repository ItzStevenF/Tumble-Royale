--!strict
--[[
	TeamLogic
	=========
	Pure helpers for Team mode (src/server/GameModes/Team.luau). No Roblox
	services, so they run under Lune in tests/TeamLogic.spec.luau.

	How a team round is sized: the round plan wants about `target` of the
	`alive` contestants to go through, so about (alive - target) should be
	knocked out. Team mode knocks out one whole team, so we pick the team
	count whose team size is closest to that number, between 2 and 4:

		alive 24, target 16  ->  8 out  ->  3 teams of 8
		alive 16, target 8   ->  8 out  ->  2 teams of 8
		alive 12, target 9   ->  3 out  ->  4 teams of 3

	The real number who qualify can differ a little from the plan; the
	match plan copes (MatchRules.targetFor works from whoever is left).
]]

local TeamLogic = {}

export type Team = { name: string, color: Color3 }

-- Original team names and colours. Index = team number.
TeamLogic.Teams = {
	{ name = "CORAL", color = Color3.fromRGB(255, 110, 120) },
	{ name = "SKY", color = Color3.fromRGB(90, 170, 255) },
	{ name = "LIME", color = Color3.fromRGB(130, 230, 90) },
	{ name = "SUNNY", color = Color3.fromRGB(255, 205, 60) },
} :: { Team }

TeamLogic.MinTeams = 2
TeamLogic.MaxTeams = 4

-- How many teams for this many players and this qualify target.
function TeamLogic.teamCount(alive: number, target: number): number
	if alive < 2 then
		return 1
	end
	local out = math.max(alive - target, 1)
	local count = math.floor(alive / out + 0.5)
	count = math.clamp(count, TeamLogic.MinTeams, TeamLogic.MaxTeams)
	return math.min(count, alive)
end

-- Deal players into `count` teams round-robin, in the order given (the
-- caller shuffles first). Returns team number per player, and each team's
-- member list. Sizes never differ by more than one.
function TeamLogic.assign<T>(players: { T }, count: number): ({ [T]: number }, { { T } })
	local teamOf: { [T]: number } = {}
	local members: { { T } } = {}
	for i = 1, count do
		members[i] = {}
	end
	for i, player in players do
		local team = (i - 1) % count + 1
		teamOf[player] = team
		table.insert(members[team], player)
	end
	return teamOf, members
end

-- Fisher-Yates shuffle with an injectable random function (tests pass a
-- fixed one). Returns a new list.
function TeamLogic.shuffled<T>(list: { T }, random: (number, number) -> number): { T }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = random(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

-- Team numbers ordered best first. Only teams in `active` (team -> true)
-- are ranked. Ties go to the lower team number (stable, never random, so
-- tests and replays agree); the HUD shows the scores, so ties are visible.
function TeamLogic.rank(scores: { number }, active: { [number]: boolean }): { number }
	local order = {}
	for team in active do
		table.insert(order, team)
	end
	table.sort(order, function(a, b)
		local sa, sb = scores[a] or 0, scores[b] or 0
		if sa ~= sb then
			return sa > sb
		end
		return a < b
	end)
	return order
end

-- The team that is knocked out: the last in the ranking. Nil when fewer
-- than two teams still have players (nobody is knocked out then).
function TeamLogic.loser(scores: { number }, active: { [number]: boolean }): number?
	local order = TeamLogic.rank(scores, active)
	if #order < 2 then
		return nil
	end
	return order[#order]
end

-- "CORAL 34 · SKY 28" style counter text, best team first.
function TeamLogic.counterText(scores: { number }, active: { [number]: boolean }): string
	local parts = {}
	for _, team in TeamLogic.rank(scores, active) do
		table.insert(parts, string.format("%s %d", TeamLogic.Teams[team].name, scores[team] or 0))
	end
	return table.concat(parts, "  ·  ")
end

return TeamLogic
