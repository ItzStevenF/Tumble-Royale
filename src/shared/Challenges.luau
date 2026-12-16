--!strict
--[[
	Challenges
	==========
	Daily and weekly goals. Pure logic (unit tested in
	tests/Challenges.spec.luau); the server stores the state in player data
	and records stats after each match.

	Each day 3 dailies are picked from DAILY_POOL, and each week 2 weeklies
	from WEEKLY_POOL. The pick depends only on the day/week number, so
	every server shows everyone the same challenges.

	Stats a challenge can count (recorded by ProgressionService):
	  matches, roundsQualified, raceQualified, survivalQualified,
	  finals, wins, topHalf

	State shape (kept in player data):
	  { daily = { key = <day>, progress = { [id] = n }, claimed = { [id] = true } },
	    weekly = { key = <week>, progress = {...}, claimed = {...} } }
]]

local Challenges = {}

export type Def = {
	id: string,
	text: string,
	stat: string,
	goal: number,
	coins: number,
	xp: number,
}

Challenges.DailyCount = 3
Challenges.WeeklyCount = 2

local DAILY_POOL: { Def } = {
	{ id = "d_play2", text = "Play 2 matches", stat = "matches", goal = 2, coins = 40, xp = 60 },
	{ id = "d_qualify3", text = "Survive 3 rounds", stat = "roundsQualified", goal = 3, coins = 50, xp = 80 },
	{ id = "d_race2", text = "Qualify from 2 race rounds", stat = "raceQualified", goal = 2, coins = 50, xp = 80 },
	{ id = "d_survive2", text = "Survive 2 survival rounds", stat = "survivalQualified", goal = 2, coins = 50, xp = 80 },
	{ id = "d_tophalf", text = "Finish a match in the top half", stat = "topHalf", goal = 1, coins = 40, xp = 60 },
	{ id = "d_final", text = "Reach a final", stat = "finals", goal = 1, coins = 60, xp = 100 },
}

local WEEKLY_POOL: { Def } = {
	{ id = "w_play15", text = "Play 15 matches", stat = "matches", goal = 15, coins = 200, xp = 300 },
	{ id = "w_qualify25", text = "Survive 25 rounds", stat = "roundsQualified", goal = 25, coins = 250, xp = 400 },
	{ id = "w_finals3", text = "Reach 3 finals", stat = "finals", goal = 3, coins = 250, xp = 400 },
	{ id = "w_win1", text = "Win a crown", stat = "wins", goal = 1, coins = 300, xp = 500 },
	{ id = "w_tophalf8", text = "Finish in the top half 8 times", stat = "topHalf", goal = 8, coins = 200, xp = 300 },
}

local byId: { [string]: Def } = {}
for _, def in DAILY_POOL do
	byId[def.id] = def
end
for _, def in WEEKLY_POOL do
	byId[def.id] = def
end

function Challenges.get(id: string): Def?
	return byId[id]
end

function Challenges.dayKey(now: number): number
	return math.floor(now / 86400)
end

-- Weeks start on Monday (1 Jan 1970 was a Thursday, hence + 3).
function Challenges.weekKey(now: number): number
	return math.floor((math.floor(now / 86400) + 3) / 7)
end

-- Deterministic pick of `count` items from `pool` for a given key.
local function pick(pool: { Def }, count: number, key: number, salt: number): { Def }
	local order = table.clone(pool)
	local seed = (key * 7919 + salt * 104729) % 2147483647
	for i = #order, 2, -1 do
		seed = (seed * 48271) % 2147483647
		local j = seed % i + 1
		order[i], order[j] = order[j], order[i]
	end
	local out = {}
	for i = 1, math.min(count, #order) do
		out[i] = order[i]
	end
	return out
end

function Challenges.daily(now: number): { Def }
	return pick(DAILY_POOL, Challenges.DailyCount, Challenges.dayKey(now), 1)
end

function Challenges.weekly(now: number): { Def }
	return pick(WEEKLY_POOL, Challenges.WeeklyCount, Challenges.weekKey(now), 2)
end

local function freshPeriod(key: number)
	return { key = key, progress = {}, claimed = {} }
end

-- Make sure state exists and belongs to the current day/week (resets
-- progress when a new day or week starts). Returns the same table.
function Challenges.refresh(state: any, now: number): any
	state = if type(state) == "table" then state else {}
	local day, week = Challenges.dayKey(now), Challenges.weekKey(now)
	if type(state.daily) ~= "table" or state.daily.key ~= day then
		state.daily = freshPeriod(day)
	end
	if type(state.weekly) ~= "table" or state.weekly.key ~= week then
		state.weekly = freshPeriod(week)
	end
	state.daily.progress = if type(state.daily.progress) == "table" then state.daily.progress else {}
	state.daily.claimed = if type(state.daily.claimed) == "table" then state.daily.claimed else {}
	state.weekly.progress = if type(state.weekly.progress) == "table" then state.weekly.progress else {}
	state.weekly.claimed = if type(state.weekly.claimed) == "table" then state.weekly.claimed else {}
	return state
end

-- Add match stats ({ matches = 1, roundsQualified = 2, ... }) to every
-- active challenge that counts them. Progress stops at the goal.
function Challenges.record(state: any, stats: { [string]: number }, now: number): any
	state = Challenges.refresh(state, now)
	local function apply(defs: { Def }, period: any)
		for _, def in defs do
			local add = stats[def.stat]
			if add and add > 0 then
				local current = tonumber(period.progress[def.id]) or 0
				period.progress[def.id] = math.min(current + add, def.goal)
			end
		end
	end
	apply(Challenges.daily(now), state.daily)
	apply(Challenges.weekly(now), state.weekly)
	return state
end

-- Claim a finished challenge. Returns the def on success, or nil + reason.
function Challenges.claim(state: any, id: string, now: number): (Def?, string?)
	state = Challenges.refresh(state, now)
	local def = byId[id]
	if not def then
		return nil, "Unknown challenge."
	end
	local period = nil
	if table.find(Challenges.daily(now), def) then
		period = state.daily
	elseif table.find(Challenges.weekly(now), def) then
		period = state.weekly
	end
	if not period then
		return nil, "That challenge isn't active."
	end
	if period.claimed[id] then
		return nil, "Already claimed."
	end
	if (tonumber(period.progress[id]) or 0) < def.goal then
		return nil, "Not finished yet."
	end
	period.claimed[id] = true
	return def, nil
end

-- A plain list the UI can draw: active challenges with progress.
function Challenges.view(state: any, now: number): { any }
	state = Challenges.refresh(state, now)
	local out = {}
	local function add(defs: { Def }, period: any, kind: string)
		for _, def in defs do
			table.insert(out, {
				id = def.id,
				kind = kind,
				text = def.text,
				goal = def.goal,
				progress = tonumber(period.progress[def.id]) or 0,
				claimed = period.claimed[def.id] == true,
				coins = def.coins,
				xp = def.xp,
			})
		end
	end
	add(Challenges.daily(now), state.daily, "Daily")
	add(Challenges.weekly(now), state.weekly, "Weekly")
	return out
end

return Challenges
