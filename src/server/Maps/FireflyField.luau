--[[
	Firefly Field (team, collect objective)
	=======================================
	A round meadow at dusk where fireflies drift above the grass. Players
	are split into teams (GameModes/Team.luau with teamObjective =
	"collect"); every firefly a member catches scores 1 for the team. When
	the timer ends, the team with the fewest fireflies is knocked out.

	What makes it different from Color Clash and Splash Square: there is
	nothing to hold on to. A firefly caught is gone (another appears
	elsewhere), so it's a race between teams to the next glow, with three
	windmill sweepers turning over the meadow and haystack bumpers near
	the edge.

	Layout (relative to the map origin, the meadow's centre):
	  meadow       a disc 80 across, top at y 0
	  windmills    three sweepers 16 long at 20 out (angles 0, 120, 240)
	  haystacks    three bumpers at 31 out (angles 67.5, 187.5, 307.5),
	               between spawn spots
	  spawns       a ring of 24 at radius 36
	  firefly spots  6 near the middle (r 10), 3 between the windmills
	               (r 20) and 6 out toward the edge (r 28)
	  edge         open: fall off and you respawn at your spawn spot
	  dark woods   y -24 (Hazard)

	Team mode only, never a final, needs 4+ contestants.
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local MEADOW_RADIUS = 40
local GRASS = Color3.fromRGB(80, 140, 90)
local GRASS_TUFT = Color3.fromRGB(110, 170, 100)
local HAY = Color3.fromRGB(225, 190, 100)
local FIREFLY = Color3.fromRGB(190, 255, 120)
local WOODS = Color3.fromRGB(25, 45, 40)
local TRUNK = Color3.fromRGB(90, 65, 45)
local LEAVES = Color3.fromRGB(45, 90, 60)

local WINDMILL_OUT = 20
local WINDMILL_ANGLES = { 0, 120, 240 }
local HAYSTACK_ANGLES = { 67.5, 187.5, 307.5 }

local function polar(angleDeg: number, distance: number): (number, number)
	local a = math.rad(angleDeg)
	return math.cos(a) * distance, math.sin(a) * distance
end

local function makeSpots(): { { number } }
	local spots = {}
	for i = 0, 5 do
		local x, z = polar(i * 60 + 30, 10)
		table.insert(spots, { x, 0, z })
	end
	-- Between the windmills (60 degrees from each).
	for _, angle in { 60, 180, 300 } do
		local x, z = polar(angle, WINDMILL_OUT)
		table.insert(spots, { x, 0, z })
	end
	-- Out toward the edge, clear of windmills and haystacks.
	for _, angle in { 30, 90, 150, 210, 270, 330 } do
		local x, z = polar(angle, 28)
		table.insert(spots, { x, 0, z })
	end
	return spots
end

local function build(model: Model, origin: Vector3)
	Build.disc(model, "Meadow", origin + Vector3.new(0, -1, 0), MEADOW_RADIUS * 2, 2, GRASS)
	Build.disc(model, "MeadowSoil", origin + Vector3.new(0, -4, 0), MEADOW_RADIUS * 2 - 4, 4, C.edge)

	for i, angle in WINDMILL_ANGLES do
		local x, z = polar(angle, WINDMILL_OUT)
		local speed = if i % 2 == 0 then -1 else 1
		local bar = Obstacles.sweeper(model, origin + Vector3.new(x, 1.6, z), 16, speed, C.spinner)
		bar.Name = "WindmillSail"
	end
	for _, angle in HAYSTACK_ANGLES do
		local x, z = polar(angle, 31)
		local hay = Obstacles.bumper(model, origin + Vector3.new(x, 0, z), 5, 4, 40)
		hay.Name = "Haystack"
		hay.Color = HAY
	end

	Build.spawnRing(model, origin, 36, 24)

	-- Grass tufts round the rim (no collision) and trees beyond it.
	for i = 0, 23 do
		local x, z = polar(i * 15 + 7.5, MEADOW_RADIUS - 1.5)
		local tuft = Build.box(model, "GrassTuft", origin + Vector3.new(x, 1, z), Vector3.new(1.2, 2, 1.2), GRASS_TUFT)
		tuft.CanCollide = false
		tuft.CanQuery = false
	end
	for i = 0, 7 do
		local x, z = polar(i * 45 + 20, MEADOW_RADIUS + 10)
		Build.box(model, "TreeTrunk", origin + Vector3.new(x, -6, z), Vector3.new(3, 30, 3), TRUNK)
		Build.part(model, {
			Name = "TreeTop",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(14, 14, 14),
			Position = origin + Vector3.new(x, 12, z),
			Color = LEAVES,
			CanCollide = false,
			CanQuery = false,
		})
	end
	Build.sign(model, "FIREFLY FIELD", origin + Vector3.new(0, 16, -(MEADOW_RADIUS + 4)), origin, Vector2.new(30, 6))

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -24, 0), Vector2.new(180, 180), WOODS)
end

return {
	id = "FireflyField",
	displayName = "Firefly Field",
	mode = "Team",
	teamObjective = "collect",
	description = "Catch fireflies for your team. The team with the fewest is out!",
	rounds = true,
	final = false,
	minPlayers = 4,
	weight = 0.8,
	timeLimit = 75,
	collectSpots = makeSpots(),
	collectAtOnce = 9,
	collectRespawn = 1.5,
	collectColor = FIREFLY,
	collectName = "Firefly",
	-- AI contestants: wander the meadow and go for fireflies they can see
	-- (BotService gives collect-objective Team maps the collect plan).
	botArea = { x = 0, z = 0, radius = 34, margin = 3 },
	build = build,
}
