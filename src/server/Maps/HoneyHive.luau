--[[
	Honey Hive (collection)
	=======================
	The fourth Collection map (GameModes/Collect.luau): inside a giant
	beehive. Grab glowing honey drops; first to the goal qualifies.

	What makes it different: height and sticky floors. Three staircases of
	round wax cells climb toward the hive wall, and the drops on the top
	cells are the easiest to keep to yourself. Three puddles of spilt honey
	on the floor slow you right down, and there are drops in those too. A
	bee buzzes round on the queen's cell in the middle.

	Layout (relative to the map origin, the hive floor's centre):
	  floor     wax disc 76 across, top at y 0, inside a round wall 10 high
	            (24 pieces at radius 38), so nobody falls out
	  queen     a cell 12 across, top at y 3, in the middle, with a bee
	            (sweeper, bar 11 long) turning on it
	  stairs    three staircases at angles 0, 120 and 240: cells 8 across
	            with tops at 2, 4 and 6, at radius 12, 19 and 26 (they
	            overlap a little, so each step is one hop)
	  honey     three Sticky puddles 10 across (SpeedFactor 0.45) at radius
	            20, angles 60, 180 and 300
	  drops     19 spots: every stair cell (9), every puddle (3), the queen's
	            cell (1) and six on the floor at radius 32
	  spawns    a ring of 24, radius 34
	  pit       y -20 (Hazard), only reached if something goes wrong

	Bots: the collect plan only picks drops up to 4 studs above them, so
	they climb one step at a time and go for the top cells once they're
	on the middle ones; they walk into the honey like anyone else.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local WAX = Color3.fromRGB(245, 205, 95)
local WAX_DARK = Color3.fromRGB(215, 165, 60)
local WALL = Color3.fromRGB(200, 140, 50)
local HONEY = Color3.fromRGB(235, 150, 20)
local BEE = Color3.fromRGB(40, 35, 30)
local DROP = Color3.fromRGB(255, 190, 30)
local PIT = Color3.fromRGB(40, 25, 10)

local FLOOR = 76
local WALL_RADIUS = 38
local QUEEN_TOP = 3
local STAIR_ANGLES = { 0, 120, 240 }
local STAIR_STEPS = { { radius = 12, top = 2 }, { radius = 19, top = 4 }, { radius = 26, top = 6 } }
local PUDDLE_ANGLES = { 60, 180, 300 }
local FLOOR_SPOT_ANGLES = { 30, 90, 150, 210, 270, 330 }

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

-- Drop spots as { x, y, z } (y = the ground's top there).
local function makeSpots(): { { number } }
	local spots = {}
	for _, angle in STAIR_ANGLES do
		for _, step in STAIR_STEPS do
			local x, z = polar(angle, step.radius)
			table.insert(spots, { x, step.top, z })
		end
	end
	for _, angle in PUDDLE_ANGLES do
		local x, z = polar(angle, 20)
		table.insert(spots, { x, 0, z })
	end
	table.insert(spots, { 0, QUEEN_TOP, 4 }) -- off-centre, beside the bee's hub
	for _, angle in FLOOR_SPOT_ANGLES do
		local x, z = polar(angle, 32)
		table.insert(spots, { x, 0, z })
	end
	return spots
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local floor = Build.disc(model, "HiveFloor", at(0, -1, 0), FLOOR, 2, WAX)
	floor.Material = Enum.Material.SmoothPlastic

	-- The hive wall: 24 pieces round the edge.
	for i = 0, 23 do
		local angle = i * 15
		local x, z = polar(angle, WALL_RADIUS)
		local piece = Build.box(model, "HiveWall", at(x, 5, z), Vector3.new(2, 10, 10.5), WALL)
		piece.CFrame = CFrame.new(piece.Position) * CFrame.Angles(0, -math.rad(angle), 0)
	end

	-- The queen's cell and its bee.
	Build.disc(model, "QueenCell", at(0, QUEEN_TOP / 2 - 0.5, 0), 12, QUEEN_TOP + 1, WAX_DARK)
	local bee = Obstacles.sweeper(model, at(0, QUEEN_TOP + 1.6, 0), 11, 0.9, BEE)
	bee.Name = "Bee"

	-- Staircases of wax cells.
	for s, angle in STAIR_ANGLES do
		for i, step in STAIR_STEPS do
			local x, z = polar(angle, step.radius)
			Build.disc(model, string.format("Cell%d_%d", s, i), at(x, step.top / 2 - 0.5, z), 8, step.top + 1, if i % 2 == 0 then WAX_DARK else WAX)
		end
	end

	-- Spilt honey: sticky puddles flush with the floor.
	for i, angle in PUDDLE_ANGLES do
		local x, z = polar(angle, 20)
		local puddle = Build.disc(model, "Honey" .. i, at(x, 0.05, z), 10, 0.1, HONEY)
		puddle.Material = Enum.Material.Glass
		puddle:AddTag(Tags.Sticky)
		puddle:SetAttribute("SpeedFactor", 0.45)
	end

	Build.spawnRing(model, origin, 34, 24)
	Build.sign(model, "HONEY HIVE", at(0, 16, WALL_RADIUS), at(0, 16, 0), Vector2.new(24, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(160, 160), PIT)
end

return {
	id = "HoneyHive",
	displayName = "Honey Hive",
	mode = "Collect",
	description = "Collect honey drops! Climb the wax cells, and watch out for sticky puddles.",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 100,
	collectSpots = makeSpots(),
	collectGoal = 7,
	collectAtOnce = 9,
	collectRespawn = 2,
	collectColor = DROP,
	collectName = "Honey Drop",
	-- AI contestants: wander the hive floor and go for drops they can reach.
	botArea = { x = 0, z = 0, radius = 33, margin = 3 },
	botKeepMoving = true,
	build = build,
}
