--[[
	Sky Garden (Hot Bomb)
	=====================
	The fifth Hot Bomb map (GameModes/Bomb.luau): a garden of floating
	islands. Some players start with a ticking bomb; touch someone to pass
	it on. The islands are joined only by short jumps, so every escape is a
	leap, and a chaser who mistimes a jump drops into the clouds. Falling
	doesn't knock you out in Hot Bomb (you're put back on a spawn island,
	bomb and all), but it costs you time.

	What makes it different from the other Hot Bomb maps: there's no wall.
	Running away means jumping, and the stepping stones between the outer
	islands are a bottleneck where one bomb holder can catch two players.

	Layout (relative to the map origin, the centre island's centre):
	  centre   an island 22 across, top at y 0, with a slow sweeper (a
	           garden rake, bar 18 long) turning on it
	  outer    six islands 16 across at radius 24 (angles 0, 60 ... 300);
	           the gap to the centre island is 5 studs
	  stones   six stepping stones 5 across at radius 27, half-way round
	           between outer islands (gaps about 3 studs each side)
	  spawns   four on each outer island, 4 studs from its centre
	  clouds   y -30 (Hazard): a fall puts you back on a spawn island

	Bots chase and flee as in Bomb Bowl (BotBrain._bomb) and jump the gaps
	(`botHopGaps`). They sometimes misjudge a jump, like players.
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local GRASS = Color3.fromRGB(130, 200, 110)
local SOIL = Color3.fromRGB(140, 105, 75)
local STONE = Color3.fromRGB(190, 185, 175)
local RAKE = Color3.fromRGB(220, 120, 60)
local FLOWER_COLORS = {
	Color3.fromRGB(250, 120, 160),
	Color3.fromRGB(255, 215, 80),
	Color3.fromRGB(160, 130, 250),
}
local CLOUD = Color3.fromRGB(245, 248, 255)

local CENTRE_DIAMETER = 22
local OUTER_DIAMETER = 16
local OUTER_RADIUS = 24
local STONE_DIAMETER = 5
local STONE_RADIUS = 27

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

-- One island: a grassy top 1 thick on a deeper soil base just under it.
local function island(model: Model, name: string, center: Vector3, diameter: number, top: Color3)
	local grass = Build.disc(model, name, center - Vector3.new(0, 0.5, 0), diameter, 1, top)
	grass.Material = if top == GRASS then Enum.Material.Grass else Enum.Material.Slate
	local soil = Build.disc(model, name .. "Soil", center - Vector3.new(0, 3, 0), diameter - 2, 4, SOIL)
	soil.Material = Enum.Material.Ground
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	island(model, "CentreIsland", at(0, 0, 0), CENTRE_DIAMETER, GRASS)
	local rake = Obstacles.sweeper(model, at(0, 1.6, 0), CENTRE_DIAMETER - 4, 0.5, RAKE)
	rake.Name = "Rake"

	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	local spawnIndex = 0
	for i = 0, 5 do
		local angle = i * 60
		local x, z = polar(angle, OUTER_RADIUS)
		island(model, "Island" .. (i + 1), at(x, 0, z), OUTER_DIAMETER, GRASS)

		-- A little flower bed on each island's outer edge (no collide).
		local fx, fz = polar(angle, OUTER_RADIUS + 5)
		Build.part(model, {
			Name = "Flowers" .. (i + 1),
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(2.5, 2.5, 2.5),
			Position = at(fx, 0.8, fz),
			Color = FLOWER_COLORS[i % #FLOWER_COLORS + 1],
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})

		-- Stepping stone half-way round to the next island.
		local sx, sz = polar(angle + 30, STONE_RADIUS)
		island(model, "Stone" .. (i + 1), at(sx, 0, sz), STONE_DIAMETER, STONE)

		-- Four spawns per outer island, facing the centre.
		for _, offset in { Vector3.new(4, 0, 0), Vector3.new(-4, 0, 0), Vector3.new(0, 0, 4), Vector3.new(0, 0, -4) } do
			spawnIndex += 1
			local position = at(x, 0, z) + offset
			local marker = Instance.new("Part")
			marker.Name = string.format("Spawn%02d", spawnIndex)
			marker.Anchored = true
			marker.CanCollide = false
			marker.CanQuery = false
			marker.CanTouch = false
			marker.Transparency = 1
			marker.Size = Vector3.new(2, 1, 2)
			marker.CFrame = CFrame.lookAt(position, Vector3.new(origin.X, position.Y, origin.Z))
			marker.Parent = spawns
		end
	end
	spawns.Parent = model

	-- Puffy clouds below (scenery), then the cloud layer that catches falls.
	for i = 0, 7 do
		local cx, cz = polar(i * 45 + 20, 20 + (i % 3) * 8)
		Build.part(model, {
			Name = "Cloud" .. (i + 1),
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(14, 6, 14),
			Position = at(cx, -16 - (i % 2) * 4, cz),
			Color = CLOUD,
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.2,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end
	Build.sign(model, "SKY GARDEN", at(0, 14, -40), at(0, 14, 0), Vector2.new(24, 6))

	Obstacles.hazardFloor(model, at(0, -30, 0), Vector2.new(200, 200), CLOUD)
end

return {
	id = "SkyGarden",
	displayName = "Sky Garden",
	mode = "Bomb",
	description = "Pass the bomb across floating islands! Every escape is a jump. Falling costs you time.",
	rounds = true,
	final = false,
	minPlayers = 4,
	weight = 0.9,
	timeLimit = 60,
	-- AI contestants: anywhere on the islands, jumping the gaps.
	botArea = { x = 0, z = 0, radius = 30, margin = 2 },
	botHopGaps = true,
	build = build,
}
