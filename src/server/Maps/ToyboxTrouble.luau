--[[
	Toybox Trouble (race)
	=====================
	You're tiny, in an enormous kid's bedroom, and the floor is lava (well,
	the carpet far below is). Climb across giant toy blocks, cross a rug
	where wind-up toy cars zoom side to side, then bounce over the bed past
	the pillows and the spinning ceiling mobile.

	Layout (relative to the map origin, players run toward +Z):
	  z -16..18    play rug (start)
	  Block Climb  z 20..68: five rows of giant toy blocks with 3-stud gaps.
	               Rows step up (top y 0, 2, 2, 4, 2); the middle row is a
	               pair of toy-train wagons sliding side to side
	  z  72..84    toy shelf, checkpoint 1 at z 78
	  Car Crossing z 84..140: a rug with four lanes of toy cars driving
	               back and forth (different speeds); spinning-top posts
	               between lanes to hide behind
	  z 140..152   rug, checkpoint 2 at z 146
	  Bed Bounce   z 152..196: the whole mattress is bouncy, so you keep
	               bouncing; pillows push you around and a mobile's arm
	               sweeps round above the middle
	  z 196..214   nightstand top, finish line at z 205
	  Carpet (Hazard) at y -12 under everything.

	Uses existing tags only: MovingPlatform (wagons, cars), Knockback
	(cars, pillows), Bouncy (mattress) and a Spinner sweeper (the mobile).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local RUG = Color3.fromRGB(110, 170, 230)
local CARPET = Color3.fromRGB(200, 90, 80)
local WOOD = Color3.fromRGB(205, 160, 110)
local SHEET = Color3.fromRGB(245, 240, 225)
local BLOCK_COLORS = {
	Color3.fromRGB(235, 80, 80),
	Color3.fromRGB(80, 160, 235),
	Color3.fromRGB(250, 205, 70),
	Color3.fromRGB(110, 200, 110),
	Color3.fromRGB(190, 120, 220),
}
local CAR_COLORS = {
	Color3.fromRGB(240, 60, 60),
	Color3.fromRGB(60, 120, 240),
	Color3.fromRGB(255, 170, 40),
	Color3.fromRGB(60, 190, 120),
}

local BLOCK = 7 -- toy blocks are 7-stud cubes (tops given below)

-- Block Climb rows: z, top height, xs. Gaps between rows are 3 studs.
local BLOCK_ROWS = {
	{ z = 24, top = 0, xs = { -10, 0, 10 } },
	{ z = 34, top = 2, xs = { -4, 4 } },
	-- z = 44 is the train (see below)
	{ z = 54, top = 4, xs = { -10, 0, 10 } },
	{ z = 64, top = 2, xs = { -4, 4 } },
}
local TRAIN_Z = 44
local TRAIN_TOP = 2

-- Car Crossing lanes: z, period (s), phase.
local CAR_LANES = {
	{ z = 92, period = 3.4, phase = 0 },
	{ z = 104, period = 2.8, phase = 0.3 },
	{ z = 116, period = 3.8, phase = 0.6 },
	{ z = 128, period = 2.4, phase = 0.1 },
}

local MATTRESS_POWER = 50 -- bounce up speed; about 7 studs high, 15 forward

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	Build.box(model, "PlayRug", at(0, -1, 1), Vector3.new(46, 2, 34), RUG)
	Build.spawnGrid(model, at(0, 0, 0), Vector3.zAxis, 24, 5)
	Build.sign(model, "TOYBOX TROUBLE", at(0, 14, 19), at(0, 14, -20), Vector2.new(34, 6))

	-- Block Climb.
	local colorIndex = 0
	for _, row in BLOCK_ROWS do
		for _, x in row.xs do
			colorIndex += 1
			Build.part(model, {
				Name = "ToyBlock",
				Size = Vector3.new(BLOCK, BLOCK, BLOCK),
				Position = at(x, row.top - BLOCK / 2, row.z),
				Color = BLOCK_COLORS[colorIndex % #BLOCK_COLORS + 1],
				Material = Enum.Material.SmoothPlastic,
			})
		end
	end
	-- Two wagons slide together (same phase), so they never meet.
	for i, x in { -6, 6 } do
		local wagon = Obstacles.movingWall(model, at(x, TRAIN_TOP - 1.5, TRAIN_Z), Vector3.new(11, 3, BLOCK), 8, 4, 0)
		wagon.Name = "TrainWagon"
		wagon.Color = BLOCK_COLORS[i + 2]
	end
	Build.box(model, "TrainTrack", at(0, TRAIN_TOP - 4, TRAIN_Z), Vector3.new(36, 1, 2), WOOD)

	Build.box(model, "ToyShelf", at(0, -1, 78), Vector3.new(40, 2, 12), WOOD)
	Obstacles.checkpoint(model, at(0, 0, 78), 40, 1)

	-- Car Crossing.
	Build.box(model, "CrossingRug", at(0, -1, 112), Vector3.new(36, 2, 56), RUG)
	for i, lane in CAR_LANES do
		local car = Obstacles.movingWall(model, at(0, 1.6, lane.z), Vector3.new(7, 3, 4), 26, lane.period, lane.phase)
		car.Name = "ToyCar"
		car.Color = CAR_COLORS[i]
		car.Material = Enum.Material.SmoothPlastic
		car:AddTag(Tags.Knockback)
		car:SetAttribute("Force", 50)
		car:SetAttribute("Up", 22)
	end
	-- Spinning-top posts between lanes (cover), clear of every car's lane.
	for _, spot in { { -12, 98 }, { 12, 110 }, { -6, 122 }, { 8, 98 }, { -12, 134 } } do
		local top = Obstacles.bumper(model, at(spot[1], 0, spot[2]), 3, 3, 30)
		top.Name = "SpinningTop"
	end
	for _, side in { -1, 1 } do
		Build.box(model, "CrossingRail", at(side * 18.5, 1, 112), Vector3.new(1, 2, 56), WOOD)
	end

	Build.box(model, "LandingRug", at(0, -1, 146), Vector3.new(36, 2, 12), RUG)
	Obstacles.checkpoint(model, at(0, 0, 146), 36, 2)

	-- Bed Bounce.
	Build.part(model, {
		Name = "Mattress",
		Size = Vector3.new(28, 2, 44),
		Position = at(0, -1, 174),
		Color = SHEET,
		Material = Enum.Material.Fabric,
		Tags = { Tags.Bouncy },
		Attributes = { Power = MATTRESS_POWER },
	})
	Build.box(model, "BedFrame", at(0, -4, 174), Vector3.new(30, 4, 46), WOOD)
	for _, x in { -8, 8 } do
		local pillow = Obstacles.bumper(model, at(x, 0, 160), 5, 3, 40)
		pillow.Name = "Pillow"
		pillow.Color = SHEET
		pillow.Material = Enum.Material.Fabric
	end
	local mobile = Obstacles.sweeper(model, at(0, 1.6, 180), 22, 0.8, BLOCK_COLORS[5])
	mobile.Name = "MobileArm"
	Build.box(model, "MobileString", at(0, 14, 180), Vector3.new(0.3, 26, 0.3), SHEET)

	-- Nightstand finish.
	Build.box(model, "Nightstand", at(0, -1, 205), Vector3.new(40, 2, 18), WOOD)
	Obstacles.finishArch(model, at(0, 0, 205), 34)

	-- The bedroom around you (scenery).
	Build.box(model, "BackWall", at(0, 30, 240), Vector3.new(200, 90, 4), Color3.fromRGB(250, 225, 170))
	for _, x in { -16, 16 } do
		Build.box(model, "BedPost", at(x, 2, 153), Vector3.new(3, 14, 3), WOOD)
	end
	Build.box(model, "GiantCrayon", at(-34, -2, 60), Vector3.new(4, 4, 40), Color3.fromRGB(80, 170, 240))
	Build.box(model, "GiantBook", at(34, 0, 120), Vector3.new(14, 8, 20), Color3.fromRGB(200, 70, 90))

	Obstacles.hazardFloor(model, at(0, -12, 100), Vector2.new(160, 260), CARPET)
end

return {
	id = "ToyboxTrouble",
	displayName = "Toybox Trouble",
	mode = "Race",
	description = "You're tiny in a giant bedroom: climb the toy blocks, dodge the toy cars and bounce across the bed!",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 130,
	-- AI contestants hop block to block down the middle, cross the car lanes
	-- (their reflexes react to the cars like any moving obstacle) and
	-- bounce straight over the bed.
	botRoute = {
		{ x = 0, z = 16, spread = 24 },
		{ x = 0, z = 24, spread = 16 },
		{ x = 0, z = 44, spread = 8 },
		{ x = 0, z = 64, spread = 8 },
		{ x = 0, z = 78, spread = 24 },
		{ x = 0, z = 112, spread = 20 },
		{ x = 0, z = 146, spread = 20 },
		{ x = 0, z = 174, spread = 14 },
		{ x = 0, z = 206, spread = 20 },
	},
	build = build,
}
