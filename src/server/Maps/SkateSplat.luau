--[[
	Skate Splat (team)
	==================
	The fifth Team map (GameModes/Team.luau, paint objective): a skate
	park where every surface is paint, the ramps included. Teams paint
	tiles by running over them; when the timer ends, the team with the
	fewest tiles is knocked out.

	What makes it different: two funboxes with ramps on both ends, so a
	quick team claims the slopes and the tops while the others fight over
	the flat. A skateboard rolls up and down the middle lane and knocks
	you over, and two grind rails are low hurdles to hop.

	Layout (relative to the map origin, the park's centre). Tiles are 6
	studs; the park is 12 x 12 cells (x and z -36..36), top at y 0:
	  funboxes  at x -18 and 18: a 12 x 12 box with its top at y 3 (four
	            tiles), and a ramp at each x end (two wedge tiles each,
	            6 long, rising 3). They sit across z -6..6.
	            Wedges: the sloped face is a WedgePart's front, so each
	            ramp looks away from its box (low edge outward).
	  floor     every cell not under a funbox or ramp: 128 tiles
	  board     a skateboard rolling along z at x 0 (MovingPlatform +
	            Knockback), from z -20 to 20, floating 0.1 above the floor
	  rails     two grind rails 1.5 high at z -24 and 24, x -8..8
	  walls     3 high round the edge, so nobody rolls off
	  spawns    a ring of 24, radius 32
	  pit       y -20 (Hazard), only reached if something goes wrong
	  In all, 144 paint tiles: 128 floor, 8 funbox tops, 8 ramp wedges.

	Bots wander the whole park and keep moving (painting is wherever they
	walk); ramps are walkable, so they paint the funboxes too.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local CONCRETE = { Color3.fromRGB(175, 175, 180), Color3.fromRGB(160, 160, 168) }
local WOOD = Color3.fromRGB(190, 150, 95)
local BODY = Color3.fromRGB(110, 110, 120)
local RAIL = Color3.fromRGB(230, 200, 60)
local BOARD = Color3.fromRGB(230, 80, 60)
local WALL = Color3.fromRGB(90, 90, 105)
local PIT = Color3.fromRGB(30, 30, 40)

local CELL = 6
local HALF = 36
local BOX_TOP = 3
local BOX_XS = { -18, 18 }

-- Is the cell centred at (x, z) under a funbox or one of its ramps?
local function underFunbox(x: number, z: number): boolean
	return math.abs(z) < 6 and math.abs(x) > 6 and math.abs(x) < 30
end

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	local tiles = Instance.new("Folder")
	tiles.Name = "PaintFloor"

	-- Flat floor tiles.
	for row = 0, 11 do
		for col = 0, 11 do
			local x = -HALF + CELL / 2 + col * CELL
			local z = -HALF + CELL / 2 + row * CELL
			if not underFunbox(x, z) then
				Build.part(tiles, {
					Name = "Tile",
					Size = Vector3.new(CELL - 0.1, 1.5, CELL - 0.1),
					Position = at(x, -0.75, z),
					Color = CONCRETE[(row + col) % 2 + 1],
					Material = Enum.Material.Concrete,
					Tags = { Tags.PaintTile },
				})
			end
		end
	end

	-- Funboxes: a plain body, four top tiles, and a wedge ramp at each end.
	for b, boxX in BOX_XS do
		Build.box(model, "FunboxBody" .. b, at(boxX, (BOX_TOP - 1.5) / 2, 0), Vector3.new(12, BOX_TOP - 1.5, 12), BODY)
		for _, dx in { -3, 3 } do
			for _, dz in { -3, 3 } do
				Build.part(tiles, {
					Name = "TopTile",
					Size = Vector3.new(CELL - 0.1, 1.5, CELL - 0.1),
					Position = at(boxX + dx, BOX_TOP - 0.75, dz),
					Color = WOOD,
					Material = Enum.Material.WoodPlanks,
					Tags = { Tags.PaintTile },
				})
			end
		end
		for _, side in { -1, 1 } do
			local rampX = boxX + side * 9
			local outward = Vector3.new(side, 0, 0)
			for _, dz in { -3, 3 } do
				Build.part(tiles, {
					ClassName = "WedgePart",
					Name = "RampTile",
					-- Local X across the ramp, Y up, Z along the slope.
					Size = Vector3.new(CELL - 0.1, BOX_TOP, CELL),
					CFrame = CFrame.lookAlong(at(rampX, BOX_TOP / 2, dz), outward),
					Color = WOOD,
					Material = Enum.Material.WoodPlanks,
					Tags = { Tags.PaintTile },
				})
			end
		end
	end
	tiles.Parent = model

	-- The skateboard: rolls along z down the middle lane (Axis "Z").
	local board = Obstacles.movingWall(model, at(0, 0.6, 0), Vector3.new(2, 1, 3), 40, 5, 0)
	board.Name = "Skateboard"
	board:SetAttribute("Axis", "Z")
	board.Color = BOARD
	board:AddTag(Tags.Knockback)
	board:SetAttribute("Force", 40)
	board:SetAttribute("Up", 18)

	-- Grind rails: low hurdles.
	for _, z in { -24, 24 } do
		Build.box(model, "Rail", at(0, 1.25, z), Vector3.new(16, 0.5, 0.6), RAIL)
		for _, x in { -7, 7 } do
			Build.box(model, "RailPost", at(x, 0.5, z), Vector3.new(0.5, 1, 0.5), RAIL)
		end
	end

	-- Low walls round the edge.
	for _, side in { -1, 1 } do
		Build.box(model, "Wall", at(0, 1.5, side * (HALF + 1)), Vector3.new(HALF * 2 + 4, 3, 2), WALL)
		Build.box(model, "Wall", at(side * (HALF + 1), 1.5, 0), Vector3.new(2, 3, HALF * 2), WALL)
	end

	Build.spawnRing(model, origin, 32, 24)
	Build.sign(model, "SKATE SPLAT", at(0, 12, HALF + 2), at(0, 12, 0), Vector2.new(24, 6))

	Obstacles.hazardFloor(model, at(0, -20, 0), Vector2.new(160, 160), PIT)
end

return {
	id = "SkateSplat",
	displayName = "Skate Splat",
	mode = "Team",
	description = "Paint the skate park for your team, ramps and all. Fewest tiles loses!",
	rounds = true,
	final = false,
	minPlayers = 4,
	weight = 0.8,
	timeLimit = 90,
	-- AI contestants: wander the whole park and keep moving (painting
	-- happens wherever they walk). The ramps are walkable.
	botArea = { x = 0, z = 0, radius = 32, margin = 2 },
	botKeepMoving = true,
	build = build,
}
