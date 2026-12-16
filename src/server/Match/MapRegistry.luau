--[[
	MapRegistry
	===========
	Every ModuleScript in src/server/Maps is a map definition. This module
	loads them all once and hands the list to MapRotation.

	A map definition is a table:
		{
			id = "WarmUpDash",          -- unique, also the Model name
			displayName = "Warm-Up Dash",
			mode = "Race",              -- a module name in src/server/GameModes
			description = "...",        -- one line for the intro card
			rounds = true,              -- can be picked for normal rounds
			final = false,              -- can be picked for the final
			minPlayers = 1, maxPlayers = 24,
			weight = 1,                 -- higher = picked more often
			timeLimit = 120,            -- seconds (default Config.Match.DefaultRoundTime)
			enabled = true,
			build = function(model: Model, origin: Vector3) ... end,
			-- or omit build and put a Model named <id> in ServerStorage.Maps
		}

	To add a map: create src/server/Maps/MyMap.luau returning such a
	table. Nothing else needs changing.
]]

local MapRegistry = {}

local Maps = script.Parent.Parent:WaitForChild("Maps")

local cache: { { [string]: any } }? = nil

function MapRegistry.all(): { { [string]: any } }
	if cache then
		return cache
	end
	local list = {}
	local seen = {}
	for _, module in Maps:GetChildren() do
		if module:IsA("ModuleScript") then
			local ok, def = pcall(require, module)
			if not ok then
				warn("[MapRegistry] Failed to load map", module.Name, def)
			elseif type(def) ~= "table" or type(def.id) ~= "string" or type(def.mode) ~= "string" then
				warn("[MapRegistry] Map module must return { id, mode, ... }:", module.Name)
			elseif seen[def.id] then
				warn("[MapRegistry] Duplicate map id:", def.id)
			else
				seen[def.id] = true
				table.insert(list, def)
			end
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	cache = list
	return list
end

function MapRegistry.get(id: string): { [string]: any }?
	for _, def in MapRegistry.all() do
		if def.id == id then
			return def
		end
	end
	return nil
end

return MapRegistry
