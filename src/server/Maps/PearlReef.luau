--[[
	Pearl Reef (Collection mode)
	============================
	A round patch of sea floor where an oyster bed has spilled its pearls.
	Grab 7 pearls to qualify (GameModes/Collect.luau).

	What makes it different from Star Catcher and Comet Hill: the whole
	reef is underwater, so gravity is low and every jump floats. Low coral
	shelves are an easy hop, but the pearls on the three tall coral towers
	are only reachable by bouncing off a jellyfish pad and drifting across.
	An eel sweeps round the middle, and a current flows across the reef
	through the middle, pushing you sideways.

	Layout (relative to the map origin, the reef's centre):
	  sea floor    a disc 80 across, top at y 0, with a low coral rim
	  shelves      4 discs 10 across, top at y 3, 18 out at 0/90/180/270
	  towers       3 discs 8 across, top at y 9, 33 out at 52.5/172.5/292.5
	               (between spawn spots), each with a jellyfish bounce pad
	               (power 50) 26 out at the same angle
	  eel          a sweeper 24 long round the centre (clears the shelves)
	  current      a WindZone strip through the middle (z -6..6), pushing +X
	  water        a LowGravity box over the whole reef (gravity 0.55)
	  pearl spots  8 on the floor (r 30), 4 on the floor near the middle
	               (r 9), 4 on the shelves and 3 on the towers
	  abyss        y -20 (Hazard): falls respawn you and you keep your pearls

	Bots: the collect plan sends them to pearls up to 4 studs above them,
	so they take the floor and shelf pearls and leave the tower pearls to
	players who use the jellyfish. They feel the low gravity, the bounce
	pads and the current just as players do (BotBody).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local SAND = Color3.fromRGB(225, 205, 150)
local SHELF = Color3.fromRGB(240, 120, 130)
local TOWER = Color3.fromRGB(250, 150, 80)
local RIM = Color3.fromRGB(200, 90, 150)
local EEL = Color3.fromRGB(70, 140, 80)
local SEAWEED = Color3.fromRGB(40, 150, 90)
local PEARL = Color3.fromRGB(245, 240, 255)
local ABYSS = Color3.fromRGB(10, 30, 70)

local FLOOR_RADIUS = 40
local SHELF_OUT, SHELF_TOP, SHELF_DIAMETER = 18, 3, 10
local TOWER_OUT, TOWER_TOP, TOWER_DIAMETER = 33, 9, 8
local TOWER_ANGLES = { 52.5, 172.5, 292.5 }
local PAD_OUT, PAD_POWER = 26, 50
local WATER_GRAVITY = 0.55
local CURRENT_STRENGTH = 9

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

local function makeSpots(): { { number } }
	local spots = {}
	for i = 0, 7 do
		local x, z = polar(i * 45 + 22.5, 30)
		table.insert(spots, { x, 0, z })
	end
	for i = 0, 3 do
		local x, z = polar(i * 90 + 45, 9)
		table.insert(spots, { x, 0, z })
	end
	for i = 0, 3 do
		local x, z = polar(i * 90, SHELF_OUT)
		table.insert(spots, { x, SHELF_TOP, z })
	end
	for _, angle in TOWER_ANGLES do
		local x, z = polar(angle, TOWER_OUT)
		table.insert(spots, { x, TOWER_TOP, z })
	end
	return spots
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	-- Sea floor and its low coral rim (24 short pieces round the edge).
	Build.disc(model, "SeaFloor", at(0, -1, 0), FLOOR_RADIUS * 2, 2, SAND).Material = Enum.Material.Sand
	for i = 0, 23 do
		local angle = i * 15
		local x, z = polar(angle, FLOOR_RADIUS - 0.75)
		local rim = Build.box(model, "CoralRim", at(x, 1, z), Vector3.new(1.5, 2, 11), RIM)
		rim.CFrame = CFrame.new(rim.Position) * CFrame.Angles(0, -math.rad(angle), 0)
	end

	-- Low shelves (an easy hop) and tall towers (bounce up to them).
	for i = 0, 3 do
		local x, z = polar(i * 90, SHELF_OUT)
		Build.disc(model, "CoralShelf", at(x, SHELF_TOP / 2, z), SHELF_DIAMETER, SHELF_TOP, SHELF)
	end
	for _, angle in TOWER_ANGLES do
		local x, z = polar(angle, TOWER_OUT)
		Build.disc(model, "CoralTower", at(x, TOWER_TOP / 2, z), TOWER_DIAMETER, TOWER_TOP, TOWER)
		local px, pz = polar(angle, PAD_OUT)
		local pad = Obstacles.bouncePad(model, at(px, 0.3, pz), 5, PAD_POWER)
		pad.Name = "Jellyfish"
	end

	-- The eel: a slow sweeper round the middle, short enough to pass
	-- inside the shelves (their inner edge is 13 out).
	Obstacles.sweeper(model, at(0, 1.6, 0), 24, 0.7, EEL).Name = "Eel"

	-- The current: a strip through the middle pushing toward +X.
	Build.zone(model, "Current", CFrame.new(at(0, 4, 0)), Vector3.new(FLOOR_RADIUS * 2, 8, 12), { Tags.WindZone }, {
		Direction = Vector3.xAxis,
		Strength = CURRENT_STRENGTH,
	})

	-- The water: low gravity over the whole reef.
	Build.zone(model, "Water", CFrame.new(at(0, 15, 0)), Vector3.new(FLOOR_RADIUS * 2 + 10, 34, FLOOR_RADIUS * 2 + 10), {
		Tags.LowGravity,
	}, { Gravity = WATER_GRAVITY })

	-- Seaweed outside the rim (scenery only).
	for i = 0, 11 do
		local x, z = polar(i * 30 + 7, FLOOR_RADIUS + 3)
		local weed = Build.box(model, "Seaweed", at(x, 4, z), Vector3.new(1, 10 + (i % 3) * 3, 1), SEAWEED)
		weed.CanCollide = false
		weed.CanQuery = false
	end

	Build.spawnRing(model, origin, 36, 24)
	Build.sign(model, "PEARL REEF", at(0, 18, FLOOR_RADIUS + 8), origin, Vector2.new(26, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(180, 180), ABYSS)
end

return {
	id = "PearlReef",
	displayName = "Pearl Reef",
	mode = "Collect",
	description = "Grab pearls on the sea floor. Bounce off the jellyfish to reach the tall coral!",
	rounds = true,
	final = false,
	minPlayers = 2,
	weight = 1,
	timeLimit = 90,
	collectSpots = makeSpots(),
	collectGoal = 7,
	collectAtOnce = 9,
	collectRespawn = 2,
	collectColor = PEARL,
	collectName = "Pearl",
	botArea = { x = 0, z = 0, radius = 32, margin = 3 },
	build = build,
}
