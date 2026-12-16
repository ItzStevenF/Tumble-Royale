--[[
	Wall Panic (race)
	=================
	A long hall where walls keep rising out of the floor and sinking back.
	Each row is five wall blocks that move on their own timing, so gaps
	open and close in a rolling wave. Run through a gap, or wait for a wall
	to sink and run over it. Stand on a block as it rises and it lifts you
	up (and back down).

	How the walls move: each block is a MovingPlatform on the Y axis
	(SurfaceService, physics-driven so anyone standing on one rides it).
	The floor is built in strips with a slot under every row of walls, so
	the blocks never rub against the floor. The slots are narrower than a
	character, so nobody falls in.

	Layout (relative to the map origin, players run toward +Z):
	  z -16..18    start plaza
	  z  18..170   hall, 40 wide, open sides over the slime
	  section 1    wall rows at z 30, 46, 62, 78 (slow: 3.4 s up and down)
	  checkpoint   z 92
	  section 2    wall rows at z 106, 120, 134, 148 (faster: 2.6 s)
	  z 162        finish line, finish plaza to z 176
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local WIDTH = 40
local BLOCKS = 5
local BLOCK_W = WIDTH / BLOCKS -- 8
local THICK = 2 -- wall thickness along Z
local SLOT = THICK + 0.6 -- floor gap under each row
local HEIGHT = 10
local UP_TOP = 9.5 -- higher than anyone can jump
local DOWN_TOP = -0.3 -- just under the floor
local HALL_START, HALL_END = 18, 170
local ROWS = {
	{ z = 30, period = 3.4 },
	{ z = 46, period = 3.4 },
	{ z = 62, period = 3.4 },
	{ z = 78, period = 3.4 },
	{ z = 106, period = 2.6 },
	{ z = 120, period = 2.6 },
	{ z = 134, period = 2.6 },
	{ z = 148, period = 2.6 },
}
local ROW_COLORS = { C.peach, C.sky, C.mint, C.grape }

local function build(model: Model, origin: Vector3)
	local function at(x: number, y: number, z: number): Vector3
		return origin + Vector3.new(x, y, z)
	end

	Build.box(model, "StartPlaza", at(0, -1, 1), Vector3.new(50, 2, 34), C.floorAlt)
	Build.spawnGrid(model, at(0, 0, 0), Vector3.zAxis, 24, 5)
	Build.sign(model, "WALL PANIC", at(0, 15, 20), at(0, 15, -20), Vector2.new(26, 5))

	-- Hall floor in strips, leaving a slot under each wall row.
	local floor = Instance.new("Folder")
	floor.Name = "HallFloor"
	local from = HALL_START
	for _, row in ROWS do
		local to = row.z - SLOT / 2
		Build.box(floor, "Floor", at(0, -1, (from + to) / 2), Vector3.new(WIDTH, 2, to - from), C.floor)
		from = row.z + SLOT / 2
	end
	Build.box(floor, "Floor", at(0, -1, (from + HALL_END) / 2), Vector3.new(WIDTH, 2, HALL_END - from), C.floor)
	floor.Parent = model

	-- The walls. Middle of travel is halfway between up and down; the
	-- phase makes a diagonal wave across each row and down the hall.
	local walls = Instance.new("Folder")
	walls.Name = "Walls"
	local midTop = (UP_TOP + DOWN_TOP) / 2
	for r, row in ROWS do
		for b = 1, BLOCKS do
			local x = -WIDTH / 2 + (b - 0.5) * BLOCK_W
			Build.part(walls, {
				Name = "WallBlock",
				Anchored = false,
				Size = Vector3.new(BLOCK_W - 0.3, HEIGHT, THICK),
				Position = at(x, midTop - HEIGHT / 2, row.z),
				Color = ROW_COLORS[(r - 1) % #ROW_COLORS + 1],
				Tags = { Tags.MovingPlatform },
				Attributes = {
					Axis = "Y",
					Travel = UP_TOP - DOWN_TOP,
					Period = row.period,
					Phase = ((b - 1) * 0.22 + (r - 1) * 0.17) % 1,
				},
			})
		end
	end
	walls.Parent = model

	Obstacles.checkpoint(model, at(0, 0, 92), WIDTH, 1)

	Build.box(model, "FinishPlaza", at(0, -1, 173), Vector3.new(50, 2, 6), C.finish)
	Obstacles.finishArch(model, at(0, 0, 162), WIDTH)

	Obstacles.hazardFloor(model, at(0, -16, 80), Vector2.new(120, 230))
end

return {
	id = "WallPanic",
	displayName = "Wall Panic",
	mode = "Race",
	description = "Walls rise and sink all the way down the hall. Find the gaps!",
	rounds = true,
	final = false,
	minPlayers = 1,
	weight = 1,
	timeLimit = 120,
	-- AI contestants: run down the hall in their lane. A raised wall is a
	-- "wall" to their reflexes (they sidestep), and stuck bots hop and try
	-- another line, so they find gaps the way a cautious player does.
	botRoute = (function()
		local route: { any } = { { x = 0, z = 14, spread = 24 } }
		for _, row in ROWS do
			table.insert(route, { x = 0, z = row.z + 4, spread = 30 })
		end
		table.insert(route, { x = 0, z = 168, spread = 20 })
		return route
	end)(),
	build = build,
}
