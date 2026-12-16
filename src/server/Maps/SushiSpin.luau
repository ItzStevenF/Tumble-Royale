--[[
	Sushi Spin (Collection)
	=======================
	The sixth Collection map (GameModes/Collect.luau): a giant sushi bar.
	A conveyor ring runs round the chef's counter and carries you with it,
	sushi pops up on the belt, on the counter, on the tables and on the
	floor, and the chef's knife (a sweeper) turns on top of the counter.

	What makes it different from the other Collection maps: the belt. Ride
	it round to the far side for free, or cut across it and fight the
	push, and the best pieces (on the counter) sit under the knife.

	Layout (relative to the map origin, the restaurant floor's centre):
	  floor    a disc 76 across, top at y 0, inside a wall 8 high (24
	           pieces at radius 38)
	  belt     a ring of 16 Conveyor segments at radius 18, 6 wide, top at
	           y 0.1, all pushing the same way round at Speed 8
	  counter  a disc 14 across, top at y 3, in the middle, with the
	           chef's knife (sweeper, bar 12 long) turning on it
	  tables   six tables 6 x 4, top at y 3, at radius 27 (angles 0, 60,
	           ... 300)
	  sushi    20 spots: 6 on the belt, 2 on the counter, 6 on the tables
	           and 6 on the floor at radius 24
	  spawns   a ring of 24, radius 34, facing in
	  pit      y -20 (Hazard), only reached if something goes wrong

	Bots wander and go for sushi they can reach (the collect plan picks
	pick-ups up to 4 studs above them, so the counter and tables count).
	The belt carries bots like anyone.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local FLOOR = Color3.fromRGB(205, 170, 125)
local WALL = Color3.fromRGB(140, 40, 40)
local BELT = Color3.fromRGB(70, 75, 85)
local COUNTER = Color3.fromRGB(235, 225, 205)
local TABLE = Color3.fromRGB(120, 80, 50)
local KNIFE = Color3.fromRGB(200, 205, 215)
local SUSHI = Color3.fromRGB(255, 140, 100)
local PIT = Color3.fromRGB(40, 30, 25)

local FLOOR_DIAMETER = 76
local WALL_RADIUS = 38
local BELT_RADIUS = 18
local BELT_SEGMENTS = 16
local COUNTER_TOP = 3
local TABLE_RADIUS = 27
local TABLE_TOP = 3

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

-- Sushi spots as { x, y, z } (y = the ground's top there).
local function makeSpots(): { { number } }
	local spots = {}
	for k = 0, 5 do
		local x, z = polar(30 + k * 60, BELT_RADIUS)
		table.insert(spots, { x, 0.1, z })
	end
	table.insert(spots, { 0, COUNTER_TOP, 4 })
	table.insert(spots, { 0, COUNTER_TOP, -4 })
	for k = 0, 5 do
		local x, z = polar(k * 60, TABLE_RADIUS)
		table.insert(spots, { x, TABLE_TOP, z })
	end
	for k = 0, 5 do
		local x, z = polar(30 + k * 60, 24)
		table.insert(spots, { x, 0, z })
	end
	return spots
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local floor = Build.disc(model, "Floor", at(0, -1, 0), FLOOR_DIAMETER, 2, FLOOR)
	floor.Material = Enum.Material.WoodPlanks
	for i = 0, 23 do
		local angle = i * 15
		local x, z = polar(angle, WALL_RADIUS)
		local piece = Build.box(model, "Wall", at(x, 4, z), Vector3.new(2, 8, 10.2), WALL)
		piece.CFrame = CFrame.new(piece.Position) * CFrame.Angles(0, -math.rad(angle), 0)
	end

	-- The conveyor ring: each segment's LookVector is the tangent, so the
	-- belt carries you round. Segments overlap a little so there's no gap.
	local segmentLength = 2 * math.pi * BELT_RADIUS / BELT_SEGMENTS + 0.4
	for i = 0, BELT_SEGMENTS - 1 do
		local angle = (i + 0.5) * 360 / BELT_SEGMENTS
		local x, z = polar(angle, BELT_RADIUS)
		local a = math.rad(angle)
		-- Tangent for increasing angle in the x/z plane.
		local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
		Build.part(model, {
			Name = "Belt" .. (i + 1),
			Size = Vector3.new(6, 1, segmentLength),
			CFrame = CFrame.lookAlong(at(x, -0.4, z), tangent),
			Color = BELT,
			Material = Enum.Material.Fabric,
			Tags = { Tags.Conveyor },
			Attributes = { Speed = 8 },
		})
	end

	-- The chef's counter and knife.
	local counter = Build.disc(model, "Counter", at(0, COUNTER_TOP / 2, 0), 14, COUNTER_TOP, COUNTER)
	counter.Material = Enum.Material.Marble
	local knife = Obstacles.sweeper(model, at(0, COUNTER_TOP + 1.6, 0), 12, 0.7, KNIFE)
	knife.Name = "ChefKnife"

	-- Tables round the room (hop up for the sushi on them).
	for k = 0, 5 do
		local angle = k * 60
		local x, z = polar(angle, TABLE_RADIUS)
		local tablePart = Build.box(model, "Table" .. (k + 1), at(x, TABLE_TOP / 2, z), Vector3.new(4, TABLE_TOP, 6), TABLE)
		tablePart.CFrame = CFrame.new(tablePart.Position) * CFrame.Angles(0, -math.rad(angle), 0)
		tablePart.Material = Enum.Material.Wood
	end

	Build.spawnRing(model, origin, 34, 24)
	Build.sign(model, "SUSHI SPIN", at(0, 14, WALL_RADIUS + 1), at(0, 14, 0), Vector2.new(24, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(160, 160), PIT)
end

return {
	id = "SushiSpin",
	displayName = "Sushi Spin",
	mode = "Collect",
	description = "Grab sushi round a giant sushi bar! Ride the conveyor ring and dodge the chef's knife.",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 100,
	collectSpots = makeSpots(),
	collectGoal = 7,
	collectAtOnce = 9,
	collectRespawn = 2,
	collectColor = SUSHI,
	collectName = "Sushi",
	-- AI contestants: wander the restaurant and go for sushi they can reach.
	botArea = { x = 0, z = 0, radius = 32, margin = 3 },
	botKeepMoving = true,
	build = build,
}
