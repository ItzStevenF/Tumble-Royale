--[[
	Frosty Fuse (Hot Bomb mode)
	===========================
	Hot Bomb on a square ice rink (GameModes/Bomb.luau). Some players start
	with a ticking bomb over their head; touch someone to pass it on, and
	don't be holding one when the timer runs out.

	What makes it different from Bomb Bowl: the ice is slippery, so turning
	sharply to dodge a chaser is hard, and a loop of four conveyor belts
	runs clockwise round the middle. Ride the belt to get away fast, or
	cut across it to catch someone riding it.

	Layout (relative to the map origin, the rink's centre):
	  rink         64 x 64 of ice (Slippery), top at y 0, with 3-tall boards
	  belt loop    four belts 8 wide arranged like a pinwheel, their middle
	               line 14 studs from the centre (inner edge 10, outer 18),
	               pushing clockwise seen from above
	  centre       a snowman bumper inside the loop
	  corners      four bumpers near the boards
	  spawns       a ring of 24 at radius 27, outside the belt loop
	  slush        y -14 (Hazard), in case someone is launched over the
	               boards: falls respawn you, bomb and all

	Bots wander inside botArea; the bomb plan (BotService) makes holders
	chase and everyone else run from holders that come close. They feel the
	ice and the belts just as players do.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors
local ICE = Color3.fromRGB(200, 235, 250)
local BOARDS = Color3.fromRGB(60, 110, 190)
local SNOW = Color3.fromRGB(250, 250, 255)
local SLUSH = Color3.fromRGB(150, 180, 200)

local HALF = 32 -- half the rink's width
local BELT_WIDTH = 8
local BELT_MID = 14 -- distance from the centre to a belt's middle line
local BELT_SPEED = 14

-- The four belts: where the middle of each one sits and which way it
-- pushes. Each covers one side of the loop plus one corner, so they never
-- overlap (a pinwheel).
local BELTS = {
	{ name = "BeltNorth", center = Vector3.new(-4, 0, BELT_MID), push = Vector3.xAxis },
	{ name = "BeltEast", center = Vector3.new(BELT_MID, 0, 4), push = -Vector3.zAxis },
	{ name = "BeltSouth", center = Vector3.new(4, 0, -BELT_MID), push = -Vector3.xAxis },
	{ name = "BeltWest", center = Vector3.new(-BELT_MID, 0, -4), push = Vector3.zAxis },
}

local function build(model: Model, origin: Vector3)
	Build.part(model, {
		Name = "Rink",
		Size = Vector3.new(HALF * 2, 2, HALF * 2),
		Position = origin + Vector3.new(0, -1, 0),
		Color = ICE,
		Material = Enum.Material.Ice,
		Tags = { Tags.Slippery },
	})

	-- Boards round the rink.
	for _, side in { -1, 1 } do
		Build.box(model, "Boards", origin + Vector3.new(side * (HALF + 0.75), 1.5, 0), Vector3.new(1.5, 3, HALF * 2 + 3), BOARDS)
		Build.box(model, "Boards", origin + Vector3.new(0, 1.5, side * (HALF + 0.75)), Vector3.new(HALF * 2, 3, 1.5), BOARDS)
	end

	-- Belt loop. Each belt's length runs along its push direction, so the
	-- part's LookVector (what Conveyor pushes along) is that direction.
	-- The loop's outer square is 36 across; each belt is that minus one
	-- belt width (28), which covers one side plus one corner.
	local length = BELT_MID * 2
	for _, belt in BELTS do
		local at = origin + belt.center + Vector3.new(0, -0.45, 0) -- top just above the ice
		Build.part(model, {
			Name = belt.name,
			Size = Vector3.new(BELT_WIDTH, 1, length),
			CFrame = CFrame.lookAlong(at, belt.push),
			Color = C.conveyor,
			Tags = { Tags.Conveyor },
			Attributes = { Speed = BELT_SPEED },
		})
	end

	-- Snowman bumper in the middle: a bumper body with a snowball head on top.
	local body = Obstacles.bumper(model, origin, 6, 3, 45)
	body.Name = "Snowman"
	body.Color = SNOW
	Build.part(model, {
		Name = "SnowmanHead",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(4, 4, 4),
		Position = origin + Vector3.new(0, 5, 0),
		Color = SNOW,
		CanCollide = false,
		CanQuery = false,
	})

	-- Corner bumpers.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Obstacles.bumper(model, origin + Vector3.new(sx * 26, 0, sz * 26), 4, 4, 45)
		end
	end

	Build.spawnRing(model, origin, 27, 24)
	Build.sign(model, "FROSTY FUSE", origin + Vector3.new(0, 14, HALF + 6), origin, Vector2.new(28, 6))

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -14, 0), Vector2.new(150, 150), SLUSH)
end

return {
	id = "FrostyFuse",
	displayName = "Frosty Fuse",
	mode = "Bomb",
	description = "Pass the bomb on slippery ice, and ride the belts to get away!",
	rounds = true,
	final = false,
	minPlayers = 4,
	weight = 1,
	timeLimit = 60,
	botArea = { x = 0, z = 0, radius = HALF - 4, margin = 3 },
	build = build,
}
