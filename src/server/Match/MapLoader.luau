--[[
	MapLoader
	=========
	Puts one round's map into the world and takes it away again.

	A map definition (see Match/MapRegistry) either:
	  * has a `build(model, origin)` function that creates the geometry in
	    code (src/server/Maps/*.luau), or
	  * names a Studio-built Model in ServerStorage.Maps (same name as the
	    map's id). It is cloned and moved to the arena origin. Its pivot
	    should be at the centre of the start area, at floor height.

	Either way the map Model must contain:
	  * a Folder "Spawns" of parts (one per starting spot; their top and
	    facing are used). At least one; extra players wrap around.
	  * whatever its game mode needs, e.g. parts tagged "Finish" for races.

	The loaded map lives in workspace.Arena (only one map at a time).
]]

local ServerStorage = game:GetService("ServerStorage")

local MapLoader = {}

export type LoadedMap = {
	def: { [string]: any },
	model: Model,
	origin: Vector3,
	spawns: { CFrame },
}

local function arenaFolder(): Folder
	local folder = workspace:FindFirstChild("Arena")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Arena"
		folder.Parent = workspace
	end
	return folder :: Folder
end

local function readSpawns(model: Model, origin: Vector3): { CFrame }
	local spawns = {}
	local folder = model:FindFirstChild("Spawns")
	if folder then
		local parts = {}
		for _, child in folder:GetChildren() do
			if child:IsA("BasePart") then
				table.insert(parts, child)
			end
		end
		table.sort(parts, function(a, b)
			return a.Name < b.Name
		end)
		for _, p in parts do
			local top = p.Position + Vector3.new(0, p.Size.Y / 2, 0)
			local look = Vector3.new(p.CFrame.LookVector.X, 0, p.CFrame.LookVector.Z)
			table.insert(spawns, CFrame.lookAlong(top, if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis))
		end
	end
	if #spawns == 0 then
		warn("[MapLoader] Map has no Spawns folder; using its origin")
		table.insert(spawns, CFrame.new(origin + Vector3.new(0, 2, 0)))
	end
	return spawns
end

function MapLoader.load(def: { [string]: any }, origin: Vector3): LoadedMap
	local container = arenaFolder()
	container:ClearAllChildren()

	local model: Model
	if def.build then
		model = Instance.new("Model")
		model.Name = def.id
		def.build(model, origin)
	else
		local templates = ServerStorage:FindFirstChild("Maps")
		local template = templates and templates:FindFirstChild(def.id)
		assert(template and template:IsA("Model"), "Map not found in ServerStorage.Maps: " .. tostring(def.id))
		model = template:Clone()
		model:PivotTo(CFrame.new(origin))
	end
	-- Parent last: tag-driven systems (spinners, hazards, ...) pick the
	-- parts up as the finished model enters the world.
	model.Parent = container

	return {
		def = def,
		model = model,
		origin = origin,
		spawns = readSpawns(model, origin),
	}
end

function MapLoader.unload(loaded: LoadedMap?)
	if loaded and loaded.model then
		loaded.model:Destroy()
	end
end

return MapLoader
