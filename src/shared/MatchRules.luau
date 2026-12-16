--!strict
--[[
	MatchRules
	==========
	Pure functions that decide how a match is split into rounds and how
	many players qualify from each one. No Roblox APIs, so it is unit
	tested with Lune (tests/MatchRules.spec.luau).

	The owner's target structure for 24 contestants:
	    Round 1: 24 -> 16   Round 2: 16 -> 10   Round 3: 10 -> 5   Final: 5 -> 1
	The same ratios are applied to any player count, so a 12-player match
	becomes 12 -> 8 -> 5 -> 3 -> 1 and a 6-player match 6 -> 4 -> 3 -> 1.

	A solo test (1 player, Studio only) plays `soloRounds` rounds where the
	single player just has to finish, so the whole loop can be tried alone.
]]

export type Round = {
	players: number, -- contestants expected at the start of this round
	qualify: number, -- how many move on (1 in the final = the champion)
	isFinal: boolean,
}

local MatchRules = {}

-- Rounds stop shrinking once this many or fewer players remain; the next
-- round is the final.
MatchRules.FINAL_AT_OR_BELOW = 3

function MatchRules.plan(playerCount: number, ratios: { number }, soloRounds: number?): { Round }
	local rounds: { Round } = {}
	if playerCount <= 0 then
		return rounds
	end
	if playerCount == 1 then
		local total = math.max(soloRounds or 1, 1)
		for i = 1, total do
			table.insert(rounds, { players = 1, qualify = 1, isFinal = i == total })
		end
		return rounds
	end

	local current = playerCount
	for _, ratio in ratios do
		if current <= MatchRules.FINAL_AT_OR_BELOW then
			break
		end
		local qualify = math.floor(current * ratio + 0.5)
		-- Always eliminate at least one player and keep at least two.
		qualify = math.clamp(qualify, 2, current - 1)
		table.insert(rounds, { players = current, qualify = qualify, isFinal = false })
		current = qualify
	end
	table.insert(rounds, { players = current, qualify = 1, isFinal = true })
	return rounds
end

-- Players can leave mid-match, so the real number still in the game can be
-- lower than planned. Keep the plan's target, but always eliminate at
-- least one player when two or more remain.
function MatchRules.targetFor(round: Round, alive: number): number
	if alive <= 0 then
		return 0
	end
	if round.isFinal then
		return 1
	end
	if alive == 1 then
		return 1
	end
	return math.clamp(round.qualify, 1, alive - 1)
end

-- English ordinal for results text: 1 -> "1st", 22 -> "22nd".
function MatchRules.ordinal(n: number): string
	local lastTwo = n % 100
	if lastTwo >= 11 and lastTwo <= 13 then
		return tostring(n) .. "th"
	end
	local last = n % 10
	if last == 1 then
		return tostring(n) .. "st"
	elseif last == 2 then
		return tostring(n) .. "nd"
	elseif last == 3 then
		return tostring(n) .. "rd"
	end
	return tostring(n) .. "th"
end

return MatchRules
