--[[
	Pillow Fort (Crown)
	===================
	The fifth Crown map (GameModes/Crown.luau): a giant kid's bedroom. The
	gold circle hops between the furniture: the top of the bed, the couch
	cushions, inside a pillow fort, the rug, and two corners of the floor.
	Each spot plays differently: the bed has a bouncy mattress next to the
	circle, the fort is a narrow tunnel you can block, the rug has a pillow
	swinging round it, and a toy car runs along the back wall past the two
	floor spots.

	What makes it different from the other Crown maps: every spot is at a
	different height or shape, so the fight changes each time it hops.

	Layout (relative to the map origin, the room's centre):
	  room    80 (x) by 60 (z), top at y 0, walls 10 high all round
	  bed     x -34..-14, z -21..-7, top at y 3, with a mattress bounce pad
	          (power 40) at its far end
	  couch   seat x 14..34, z -26..-18, top at y 3; backrest and arms
	  fort    two pillow walls at x +-4 (6.5 high) and a roof, z 1..15;
	          inside is 6.5 wide
	  rug     a round rug at (0, -10) with a pillow (sweeper, 16 long)
	          turning on it
	  car     a toy car (MovingPlatform, no-collide Knockback) driving
	          along x at z 23, travel 50
	  spots   bed (-22, 3, -14), couch (24, 3, -21), fort (0, 0, 8),
	          rug (0, 0, -10), floor (-24, 0, 18) and (26, 0, 16)
	  spawns  24 in columns at x +-10 and +-16, clear of everything above
	  pit     y -20 (Hazard), only reached if something goes wrong

	Bots follow the gold circle (crown plan), hop onto the bed and couch
	with their usual jumps, and feel the pillow and car like players.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local CrownZone = require(script.Parent.Parent.Util.CrownZone)
local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local FLOORBOARD = Color3.fromRGB(190, 150, 110)
local WALLPAPER = Color3.fromRGB(170, 200, 235)
local BED = Color3.fromRGB(120, 90, 160)
local SHEET = Color3.fromRGB(240, 240, 250)
local COUCH = Color3.fromRGB(210, 100, 80)
local PILLOW = Color3.fromRGB(250, 235, 180)
local RUG = Color3.fromRGB(90, 170, 150)
local CAR = Color3.fromRGB(230, 50, 60)
local WOOD = Color3.fromRGB(140, 95, 60)
local GOLD = Color3.fromRGB(255, 205, 60)
local PIT = Color3.fromRGB(40, 35, 45)

local HALF_X = 40
local HALF_Z = 30
local WALL_HEIGHT = 10
local RADIUS = 4.5 -- crown zone radius: small enough to fit inside the fort

-- Crown spots as { x, y, z } (y = the ground's top there).
local SPOTS = {
	{ -22, 3, -14 }, -- bed
	{ 0, 0, 8 }, -- inside the fort
	{ 24, 3, -21 }, -- couch cushions
	{ -24, 0, 18 }, -- floor by the bookshelf
	{ 0, 0, -10 }, -- the rug
	{ 26, 0, 16 }, -- floor by the toy chest
}

local function spawnSpots(): { Vector3 }
	local spots = {}
	for _, x in { -10, 10 } do
		for _, z in { -26, -20, -14, -8, -2, 4, 10, 16 } do
			table.insert(spots, Vector3.new(x, 0, z))
		end
	end
	for _, x in { -16, 16 } do
		for _, z in { -2, 4, 10, 16 } do
			table.insert(spots, Vector3.new(x, 0, z))
		end
	end
	return spots
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local floor = Build.box(model, "Floor", at(0, -1, 0), Vector3.new(HALF_X * 2, 2, HALF_Z * 2), FLOORBOARD)
	floor.Material = Enum.Material.WoodPlanks
	for i, side in { 1, -1 } do
		Build.box(
			model,
			"WallX" .. i,
			at(0, WALL_HEIGHT / 2, side * (HALF_Z + 1)),
			Vector3.new(HALF_X * 2 + 4, WALL_HEIGHT, 2),
			WALLPAPER
		)
		Build.box(model, "WallZ" .. i, at(side * (HALF_X + 1), WALL_HEIGHT / 2, 0), Vector3.new(2, WALL_HEIGHT, HALF_Z * 2), WALLPAPER)
	end

	-- The bed: frame, sheet on top, and a bouncy patch of mattress.
	Build.box(model, "BedFrame", at(-24, 1, -14), Vector3.new(20, 2, 14), BED)
	Build.box(model, "BedSheet", at(-24, 2.5, -14), Vector3.new(20, 1, 14), SHEET)
	Build.box(model, "Headboard", at(-35, 3.5, -14), Vector3.new(2, 7, 14), WOOD)
	local mattress = Obstacles.bouncePad(model, at(-31, 3.3, -14), 5, 40)
	mattress.Name = "Mattress"

	-- The couch: seat, backrest and arms.
	Build.box(model, "CouchSeat", at(24, 1.5, -22), Vector3.new(20, 3, 8), COUCH)
	Build.box(model, "CouchBack", at(24, 4, -27), Vector3.new(20, 8, 2), COUCH)
	for i, x in { 13, 35 } do
		Build.box(model, "CouchArm" .. i, at(x, 2.5, -22), Vector3.new(2, 5, 8), COUCH)
	end

	-- The pillow fort: two walls and a roof, a tunnel along z.
	for i, x in { -4, 4 } do
		Build.box(model, "FortWall" .. i, at(x, 3.25, 8), Vector3.new(1.5, 6.5, 14), PILLOW)
	end
	Build.box(model, "FortRoof", at(0, 7.25, 8), Vector3.new(10, 1.5, 14), PILLOW)

	-- The rug (flush scenery) and the pillow that turns on it.
	local rug = Build.disc(model, "Rug", at(0, 0.02, -10), 18, 0.04, RUG)
	rug.CanCollide = false
	rug.CanQuery = false
	rug.Material = Enum.Material.Fabric
	local pillow = Obstacles.sweeper(model, at(0, 1.6, -10), 16, 0.6, PILLOW)
	pillow.Name = "SwingingPillow"

	-- Scenery by the floor spots: a bookshelf and a toy chest.
	Build.box(model, "Bookshelf", at(-38, 6, 14), Vector3.new(3, 12, 14), WOOD)
	Build.box(model, "ToyChest", at(34, 1.5, 6), Vector3.new(6, 3, 8), WOOD)

	-- The toy car along the back wall (no-collide, knocks you back).
	local car = Obstacles.movingWall(model, at(0, 1.2, 23), Vector3.new(4, 2, 3), 50, 6, 0)
	car.Name = "ToyCar"
	car.Color = CAR
	car.CanCollide = false
	car:AddTag(Tags.Knockback)
	car:SetAttribute("Force", 40)
	car:SetAttribute("Up", 16)

	local first = SPOTS[1]
	CrownZone.build(model, origin + Vector3.new(first[1], first[2], first[3]), RADIUS, GOLD)

	-- Spawns, facing the middle of the room.
	local spawns = Instance.new("Folder")
	spawns.Name = "Spawns"
	for i, spot in spawnSpots() do
		local position = at(spot.X, 0, spot.Z)
		local marker = Instance.new("Part")
		marker.Name = string.format("Spawn%02d", i)
		marker.Anchored = true
		marker.CanCollide = false
		marker.CanQuery = false
		marker.CanTouch = false
		marker.Transparency = 1
		marker.Size = Vector3.new(2, 1, 2)
		marker.CFrame = CFrame.lookAt(position, Vector3.new(origin.X, position.Y, origin.Z))
		marker.Parent = spawns
	end
	spawns.Parent = model

	Build.sign(model, "PILLOW FORT", at(0, WALL_HEIGHT + 4, HALF_Z + 2), at(0, WALL_HEIGHT + 4, 0), Vector2.new(26, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(180, 180), PIT)
end

return {
	id = "PillowFort",
	displayName = "Pillow Fort",
	mode = "Crown",
	description = "Hold the gold circle as it hops round a giant bedroom: the bed, the couch, inside the pillow fort!",
	rounds = true,
	final = false,
	minPlayers = 2,
	weight = 0.9,
	timeLimit = 120,
	crownSpots = SPOTS,
	crownRadius = RADIUS,
	crownMoveEvery = 12,
	crownGoal = 15,
	-- AI contestants follow the gold circle (crown plan) and hop onto the
	-- bed and couch with their usual jumps.
	botArea = { x = 0, z = 0, radius = 26, margin = 3 },
	build = build,
}
