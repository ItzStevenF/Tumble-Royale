--[[
	Pinball Palace (Pad Grab)
	=========================
	A walled square arena built like the inside of a giant pinball table.
	Twenty-four pads sit in a 5 x 5 grid (the middle square is the
	launcher, no pad). Round bumpers between the pads bounce you away, and
	four short flipper bars spin over the middle of each side, so the
	quickest way to a lit pad is rarely a straight line. The walls keep
	everyone in: nobody falls off here, it's all about shoving and timing.

	Layout (relative to the map origin, the arena's centre):
	  floor     76 x 76, top at y 0; walls 4 high round the edge (x/z +-37)
	  pads      grid at -28, -14, 0, 14, 28 on both axes, minus the centre
	            (24 pads, each 7 across; GameModes/Pads builds them)
	  bumpers   8 posts: 4 at (+-7, +-7), 4 at (+-21, +-21)
	  flippers  4 sweepers 13 long at (0, +-21) and (+-21, 0), turning in
	            alternate directions
	  launcher  a bumper in the centre
	  spawns    ring of 24 at radius 34 (clear of the corner bumpers)
]]

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local FLOOR = Color3.fromRGB(30, 34, 70)
local LINES = Color3.fromRGB(90, 220, 255)
local WALL = Color3.fromRGB(200, 60, 130)
local BUMPER = Color3.fromRGB(255, 90, 110)
local FLIPPER = Color3.fromRGB(255, 200, 60)

local GRID = { -28, -14, 0, 14, 28 }
local HALF = 37 -- wall line

local function padSpots(): { { x: number, y: number, z: number } }
	local spots = {}
	for _, x in GRID do
		for _, z in GRID do
			if not (x == 0 and z == 0) then
				table.insert(spots, { x = x, y = 0, z = z })
			end
		end
	end
	return spots
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	Build.box(model, "TableFloor", at(0, -1, 0), Vector3.new(HALF * 2 + 2, 2, HALF * 2 + 2), FLOOR)
	-- Glowing lane lines between the pad rows (flat, scenery).
	for _, offset in { -21, -7, 7, 21 } do
		for _, axis in { "x", "z" } do
			Build.part(model, {
				Name = "LaneLine",
				Size = if axis == "x" then Vector3.new(0.4, 0.1, HALF * 2) else Vector3.new(HALF * 2, 0.1, 0.4),
				Position = if axis == "x" then at(offset, 0.02, 0) else at(0, 0.02, offset),
				Color = LINES,
				Material = Enum.Material.Neon,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
			})
		end
	end

	-- Walls (players can't fall off this table).
	for _, side in { -1, 1 } do
		Build.box(model, "Wall", at(side * (HALF + 1), 2, 0), Vector3.new(2, 4, HALF * 2 + 4), WALL)
		Build.box(model, "Wall", at(0, 2, side * (HALF + 1)), Vector3.new(HALF * 2 + 4, 4, 2), WALL)
	end

	-- Bumpers.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			for _, d in { 7, 21 } do
				local bumper = Obstacles.bumper(model, at(sx * d, 0, sz * d), 4, 3, 55)
				bumper.Color = BUMPER
			end
		end
	end
	local launcher = Obstacles.bumper(model, at(0, 0, 0), 6, 4, 65)
	launcher.Name = "Launcher"
	launcher.Color = FLIPPER

	-- Flippers: short spinning bars, alternate directions.
	local flippers = { { x = 0, z = 21, speed = 1.2 }, { x = 21, z = 0, speed = -1.2 }, { x = 0, z = -21, speed = 1.2 }, { x = -21, z = 0, speed = -1.2 } }
	for _, f in flippers do
		local bar = Obstacles.sweeper(model, at(f.x, 1.6, f.z), 13, f.speed, FLIPPER)
		bar.Name = "Flipper"
	end

	Build.spawnRing(model, origin, 34, 24)

	-- Scoreboard (scenery) above the far wall.
	Build.sign(model, "PINBALL PALACE", at(0, 20, HALF + 6), origin, Vector2.new(32, 6))
	Build.sign(model, "Lit pad? GRAB IT!", at(0, 14.5, HALF + 6), origin, Vector2.new(24, 3))
	for i, x in { -24, -12, 12, 24 } do
		Build.part(model, {
			Name = "TableLight",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(3, 3, 3),
			Position = at(x, 8, HALF + 3),
			Color = if i % 2 == 0 then LINES else C.bounce,
			Material = Enum.Material.Neon,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
	end

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(160, 160))
end

return {
	id = "PinballPalace",
	displayName = "Pinball Palace",
	mode = "Pads",
	description = "Bumpers, flippers and 24 pads. When they light up, shove your way onto one!",
	rounds = true,
	final = true,
	minPlayers = 1,
	weight = 1,
	timeLimit = 150,
	padSpots = padSpots(),
	padSize = 7,
	padCut = 0.25,
	padRoam = { 4, 7 },
	padGrab = 5,
	-- AI contestants wander the table and run for a free lit pad; their
	-- reflexes dodge bumpers and hop flippers like any obstacle.
	botArea = { x = 0, z = 0, radius = 33, margin = 3 },
	botKeepMoving = true,
	build = build,
}
