--[[
	Splash Square (team)
	====================
	A round town square tiled in paving stones, high above a pond. Teams
	paint the stones by running over them (tag `PaintTile`, see
	GameModes/Team.luau). When the timer ends, the team with the fewest
	stones is knocked out.

	What makes it different from Color Clash: no sweeper in the middle.
	Instead four big street rollers trundle back and forth across the
	square in lanes and knock you aside, so you paint between them and
	watch for the next one coming. A fountain in the centre is a bumper
	that bounces people off.

	Layout (relative to the map origin):
	  floor      6-stud stones in a circle, radius 38, top at y 0
	  rollers    lanes at z -24, -12, 12 and 24, moving along x; the outer
	             two travel less because the circle is narrower there
	  fountain   a bumper 8 across at the centre (between the inner lanes)
	  spawns     a ring of 24 at radius 33, outside every roller's reach
	  edges      open: fall off and you respawn at your spawn spot
	  pond       y -30 (Hazard)

	Team mode only, never a final, needs 4+ contestants.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local TILE = 6
local RADIUS = 38
local STONE = { Color3.fromRGB(226, 218, 204), Color3.fromRGB(205, 196, 182) }
local ROLLER = Color3.fromRGB(240, 196, 70)
local POND = Color3.fromRGB(70, 150, 170)

-- Roller lanes: z position, how far it travels, how long a round trip
-- takes and where in the trip it starts. Neighbouring lanes start half a
-- trip apart so the square is never closed off.
local LANES = {
	{ z = -24, travel = 30, period = 7, phase = 0 },
	{ z = -12, travel = 50, period = 8, phase = 4 },
	{ z = 12, travel = 50, period = 8, phase = 0 },
	{ z = 24, travel = 30, period = 7, phase = 3.5 },
}

local function build(model: Model, origin: Vector3)
	-- Paving stones: a square grid trimmed to a circle.
	local floor = Instance.new("Folder")
	floor.Name = "PaintFloor"
	local count = math.floor(RADIUS * 2 / TILE)
	local first = -(count - 1) / 2 * TILE
	for row = 1, count do
		for col = 1, count do
			local x = first + (col - 1) * TILE
			local z = first + (row - 1) * TILE
			if math.sqrt(x * x + z * z) <= RADIUS - TILE / 2 then
				Build.part(floor, {
					Name = string.format("Stone_%d_%d", row, col),
					Size = Vector3.new(TILE, 1.5, TILE),
					Position = origin + Vector3.new(x, -0.75, z),
					Color = STONE[(row + col) % 2 + 1],
					Material = Enum.Material.Slate, -- turns smooth once painted
					Tags = { Tags.PaintTile },
				})
			end
		end
	end
	floor.Parent = model
	-- A rim under the stones so the edge reads as solid stone, not a jagged grid.
	Build.disc(model, "SquareBase", origin + Vector3.new(0, -3, 0), RADIUS * 2 + 2, 3, C.edge)

	Build.spawnRing(model, origin, 33, 24)

	-- Street rollers.
	for i, lane in LANES do
		local roller = Obstacles.movingWall(model, origin + Vector3.new(0, 1.8, lane.z), Vector3.new(4, 3.4, 9), lane.travel, lane.period, lane.phase)
		roller.Name = "Roller" .. i
		roller.Color = ROLLER
		roller.Material = Enum.Material.SmoothPlastic
		roller:AddTag(Tags.Knockback)
		roller:SetAttribute("Force", 45)
		roller:SetAttribute("Up", 18)
	end

	-- Fountain: a wide bumper in the middle, with a decorative spout on top.
	local fountain = Obstacles.bumper(model, origin, 8, 3, 40)
	fountain.Name = "Fountain"
	fountain.Color = POND
	local spout = Build.box(model, "FountainSpout", origin + Vector3.new(0, 4.5, 0), Vector3.new(1.5, 3, 1.5), C.bounce)
	spout.CanCollide = false
	spout.Material = Enum.Material.Neon

	-- Lamp posts round the edge (decoration, outside the floor).
	for i = 0, 7 do
		local a = math.rad(i * 45 + 22.5)
		local p = origin + Vector3.new(math.cos(a) * (RADIUS + 4), 0, math.sin(a) * (RADIUS + 4))
		Build.box(model, "LampPost", p + Vector3.new(0, -8, 0), Vector3.new(1.5, 28, 1.5), C.edge)
		local lamp = Build.box(model, "Lamp", p + Vector3.new(0, 6.5, 0), Vector3.new(3, 3, 3), ROLLER)
		lamp.Material = Enum.Material.Neon
	end
	Build.sign(model, "SPLASH SQUARE", origin + Vector3.new(0, 16, RADIUS + 6), origin, Vector2.new(32, 6))

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -30, 0), Vector2.new(180, 180), POND)
end

return {
	id = "SplashSquare",
	displayName = "Splash Square",
	mode = "Team",
	description = "Paint the town square in your team's colour, dodging the street rollers. Fewest stones loses!",
	rounds = true,
	final = false,
	minPlayers = 4,
	weight = 0.8,
	timeLimit = 90,
	-- AI contestants: wander the whole square and keep moving (painting
	-- happens wherever they walk). Their reflexes dodge the rollers.
	botArea = { x = 0, z = 0, radius = 32, margin = 2 },
	botKeepMoving = true,
	build = build,
}
