--!strict
--[[
	PlayerData
	==========
	The shape of one player's saved data, and the function that turns
	whatever came out of the DataStore (old versions, missing fields, bad
	values) into a clean, current table. Pure and unit tested
	(tests/PlayerData.spec.luau). Services/DataService does the loading
	and saving.

	Fields:
	  version         schema version (PlayerData.Version)
	  coins, xp       currencies (xp is total ever earned)
	  crowns          matches won
	  stats           lifetime counters (matches, roundsQualified, finals,
	                  wins, raceQualified, survivalQualified, topHalf)
	  owned           { [itemId] = true }
	  equipped        { [category] = itemId }
	  settings        player options (see SettingsSchema)
	  challenges      see Challenges
	  firstJoin       os.time() of the first visit

	Changing the shape: bump Version and handle the old shape in reconcile.
]]

local PlayerData = {}

PlayerData.Version = 1

PlayerData.StatNames = { "matches", "roundsQualified", "finals", "wins", "raceQualified", "survivalQualified", "topHalf" }

export type Catalog = {
	-- item id -> its category, or nil if no such item
	categoryOf: (id: string) -> string?,
	defaults: { [string]: string }, -- category -> default item id
	freeIds: { string },
	sanitizeSettings: (raw: any) -> { [string]: any },
}

local function nonNegativeInt(value: any): number
	local n = tonumber(value)
	if not n or n ~= n or n == math.huge or n == -math.huge then
		return 0
	end
	return math.max(math.floor(n), 0)
end

function PlayerData.new(catalog: Catalog, now: number): { [string]: any }
	return PlayerData.reconcile(nil, catalog, now)
end

-- Clean any saved table into the current shape. Never errors.
function PlayerData.reconcile(raw: any, catalog: Catalog, now: number): { [string]: any }
	local src = if type(raw) == "table" then raw else {}
	local data: { [string]: any } = {}
	data.version = PlayerData.Version
	data.coins = nonNegativeInt(src.coins)
	data.xp = nonNegativeInt(src.xp)
	data.crowns = nonNegativeInt(src.crowns)
	data.firstJoin = if type(src.firstJoin) == "number" then src.firstJoin else now

	data.stats = {}
	local stats = if type(src.stats) == "table" then src.stats else {}
	for _, name in PlayerData.StatNames do
		data.stats[name] = nonNegativeInt(stats[name])
	end

	-- Owned items: only real items; free items always owned.
	data.owned = {}
	if type(src.owned) == "table" then
		for id, has in src.owned do
			if type(id) == "string" and has == true and catalog.categoryOf(id) then
				data.owned[id] = true
			end
		end
	end
	for _, id in catalog.freeIds do
		data.owned[id] = true
	end

	-- Equipped: must be owned and in the right category, else the default.
	data.equipped = {}
	local equipped = if type(src.equipped) == "table" then src.equipped else {}
	for category, default in catalog.defaults do
		local id = equipped[category]
		if type(id) == "string" and data.owned[id] and catalog.categoryOf(id) == category then
			data.equipped[category] = id
		else
			data.equipped[category] = default
		end
	end

	data.settings = catalog.sanitizeSettings(src.settings)
	data.challenges = if type(src.challenges) == "table" then src.challenges else {}
	return data
end

return PlayerData
