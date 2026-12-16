--[[
	Dodgem Derby (Pad Grab)
	=======================
	The fourth Pad Grab map (GameModes/Pads.luau): a fairground dodgem
	floor. The 24 grab pads sit in a grid of four rows, and five bumper
	cars zoom up and down the lanes between and around the rows. When the
	pads light up you have to cross a lane or two to reach a lit one, and
	a car that catches you knocks you flying.

	What makes it different from Party Plaza, Pinball Palace and Lily
	Lagoon: the danger runs in straight lines you can learn. Wait for a
	car to pass, then dash.

	Layout (relative to the map origin, the floor's centre):
	  floor   72 (x) by 56 (z), top at y 0, with a wall 4 high all round
	  pads    a 6 x 4 grid: x -25, -15, -5, 5, 15, 25 and z -18, -6, 6, 18
	  lanes   five lanes along x at z -24.5, -12, 0, 12 and 24.5, each
	          with one car (MovingPlatform, 5 x 2.5 x 3, travel 58). Cars
	          don't collide (Knockback works by overlap, see
	          Shared/Tags), so they never jam on a pad or the wall; they
	          stay at least 1 stud clear of every pad edge anyway.
	  spawns  24: between the pads on each row (x -20 .. 20) and four at
	          x +-30 on the two middle rows, facing the middle
	  pit     y -20 (Hazard), only reached if something goes wrong

	Bots wander the floor and run for a pad once they notice the pads light
	up (BotBrain._pads). They feel the cars' knockback like players and
	don't time the lanes, which is a fair mistake for a contestant to make.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local FLOOR = Color3.fromRGB(60, 65, 80)
local STRIPE = Color3.fromRGB(250, 210, 70)
local WALL = Color3.fromRGB(230, 60, 70)
local CAR_COLORS = {
	Color3.fromRGB(80, 170, 240),
	Color3.fromRGB(250, 140, 50),
	Color3.fromRGB(130, 220, 110),
	Color3.fromRGB(200, 110, 230),
	Color3.fromRGB(250, 220, 80),
}
local PIT = Color3.fromRGB(30, 30, 40)

local HALF_X = 36
local HALF_Z = 28
local WALL_HEIGHT = 4
local PAD_XS = { -25, -15, -5, 5, 15, 25 }
local PAD_ZS = { -18, -6, 6, 18 }
-- Lanes: z, period (seconds for a full there-and-back), phase (0..1).
local LANES = {
	{ z = -24.5, period = 7, phase = 0 },
	{ z = -12, period = 5.5, phase = 0.3 },
	{ z = 0, period = 6.5, phase = 0.6 },
	{ z = 12, period = 5, phase = 0.15 },
	{ z = 24.5, period = 7.5, phase = 0.45 },
}
local CAR_SIZE = Vector3.new(5, 2.5, 3)
local CAR_TRAVEL = 58

local function padSpots(): { { x: number, y: number, z: number } }
	local spots = {}
	for _, z in PAD_ZS do
		for _, x in PAD_XS do
			table.insert(spots, { x = x, y = 0, z = z })
		end
	end
	return spots
end

local function spawnSpots(): { Vector3 }
	local spots = {}
	for _, z in PAD_ZS do
		for _, x in { -20, -10, 0, 10, 20 } do
			table.insert(spots, Vector3.new(x, 0, z))
		end
	end
	for _, x in { -30, 30 } do
		for _, z in { -6, 6 } do
			table.insert(spots, Vector3.new(x, 0, z))
		end
	end
	return spots
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	Build.box(model, "Floor", at(0, -1, 0), Vector3.new(HALF_X * 2, 2, HALF_Z * 2), FLOOR)

	-- Walls: long sides along x, short sides along z.
	for i, side in { 1, -1 } do
		Build.box(model, "WallX" .. i, at(0, WALL_HEIGHT / 2, side * (HALF_Z + 1)), Vector3.new(HALF_X * 2 + 4, WALL_HEIGHT, 2), WALL)
		Build.box(model, "WallZ" .. i, at(side * (HALF_X + 1), WALL_HEIGHT / 2, 0), Vector3.new(2, WALL_HEIGHT, HALF_Z * 2), WALL)
	end

	-- Lane stripes painted flush on the floor (scenery), and one car per lane.
	for i, lane in LANES do
		local stripe = Build.box(model, "LaneStripe" .. i, at(0, 0.02, lane.z), Vector3.new(HALF_X * 2 - 4, 0.04, 0.4), STRIPE)
		stripe.Material = Enum.Material.Neon
		stripe.CanCollide = false
		stripe.CanQuery = false

		local car = Obstacles.movingWall(model, at(0, 1.4, lane.z), CAR_SIZE, CAR_TRAVEL, lane.period, lane.phase)
		car.Name = "Car" .. i
		car.Color = CAR_COLORS[i]
		car.CanCollide = false -- knockback is an overlap check; no jamming
		car:AddTag(Tags.Knockback)
		car:SetAttribute("Force", 45)
		car:SetAttribute("Up", 18)
	end

	-- Spawns, facing the middle.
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
		local facing = if math.abs(spot.X) < 1 and math.abs(spot.Z) < 1
			then position + Vector3.new(0, 0, 1)
			else Vector3.new(origin.X, position.Y, origin.Z)
		marker.CFrame = CFrame.lookAt(position, facing)
		marker.Parent = spawns
	end
	spawns.Parent = model

	Build.sign(model, "DODGEM DERBY", at(0, 12, HALF_Z + 3), at(0, 12, 0), Vector2.new(28, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(160, 160), PIT)
end

return {
	id = "DodgemDerby",
	displayName = "Dodgem Derby",
	mode = "Pads",
	description = "Bumper cars zoom down the lanes! When the pads light up, time your dash and grab one.",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 1,
	timeLimit = 150,
	padSpots = padSpots(),
	padSize = 7,
	padCut = 0.25,
	padRoam = { 5, 8 },
	padGrab = 5,
	-- AI contestants wander the floor and run for a pad once they notice
	-- the pads light up.
	botArea = { x = 0, z = 0, radius = 26, margin = 2 },
	botKeepMoving = true,
	build = build,
}
