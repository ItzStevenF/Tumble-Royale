--!strict
--[[
	MapRotation
	===========
	Pure map picker (unit tested). Given every registered map, the number
	of players in the round and whether it is the final, returns one map:

	  * only enabled maps that fit the player count
	  * final rounds use maps marked `final = true`; other rounds use maps
	    marked `rounds = true` (a map can be both)
	  * maps played recently are avoided while there is any alternative
	  * a different game mode than last round is preferred (variety), as
	    long as some fresh map with another mode exists
	  * `weight` (default 1) makes a map come up more or less often
	  * if no map fits the final/round rule, any map that fits the player
	    count is used, so a match never stalls

	`random` returns a number in [0, 1) (math.random or Random:NextNumber).
]]

export type MapDef = {
	id: string,
	enabled: boolean?,
	minPlayers: number?,
	maxPlayers: number?,
	rounds: boolean?,
	final: boolean?,
	weight: number?,
	[string]: any,
}

export type PickOptions = {
	playerCount: number,
	isFinal: boolean,
	recent: { string }?,
	lastMode: string?, -- mode of the previous round, avoided if possible
}

local MapRotation = {}

local function fitsPlayers(map: MapDef, count: number): boolean
	if map.enabled == false then
		return false
	end
	if map.minPlayers and count < map.minPlayers then
		return false
	end
	if map.maxPlayers and count > map.maxPlayers then
		return false
	end
	return true
end

local function weightedPick(list: { MapDef }, random: () -> number): MapDef?
	local total = 0
	for _, map in list do
		total += math.max(map.weight or 1, 0)
	end
	if total <= 0 then
		return list[1]
	end
	local roll = random() * total
	for _, map in list do
		roll -= math.max(map.weight or 1, 0)
		if roll < 0 then
			return map
		end
	end
	return list[#list]
end

function MapRotation.candidates(maps: { MapDef }, options: PickOptions): { MapDef }
	local result = {}
	for _, map in maps do
		if fitsPlayers(map, options.playerCount) then
			local wanted = if options.isFinal then map.final == true else map.rounds == true
			if wanted then
				table.insert(result, map)
			end
		end
	end
	if #result == 0 then
		-- Fallback: anything that fits the player count.
		for _, map in maps do
			if fitsPlayers(map, options.playerCount) then
				table.insert(result, map)
			end
		end
	end
	return result
end

function MapRotation.pick(maps: { MapDef }, options: PickOptions, random: () -> number): MapDef?
	local candidates = MapRotation.candidates(maps, options)
	if #candidates == 0 then
		return nil
	end
	local recentSet = {}
	for _, id in options.recent or {} do
		recentSet[id] = true
	end
	local fresh = {}
	for _, map in candidates do
		if not recentSet[map.id] then
			table.insert(fresh, map)
		end
	end
	local pool = if #fresh > 0 then fresh else candidates
	if options.lastMode then
		local otherMode = {}
		for _, map in pool do
			if map.mode ~= options.lastMode then
				table.insert(otherMode, map)
			end
		end
		if #otherMode > 0 then
			pool = otherMode
		end
	end
	return weightedPick(pool, random)
end

-- Keeps the `recent` list at most `memory` long, newest last.
function MapRotation.remember(recent: { string }, id: string, memory: number)
	table.insert(recent, id)
	while #recent > memory do
		table.remove(recent, 1)
	end
end

return MapRotation
