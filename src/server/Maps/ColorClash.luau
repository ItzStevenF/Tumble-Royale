--[[
	Color Clash (team)
	==================
	A square floor of 144 plain tiles over the slime. Teams paint tiles by
	running over them (tag `PaintTile`, see GameModes/Team.luau). When the
	timer ends, the team with the fewest tiles is knocked out.

	Layout (relative to the map origin):
	  floor      12 x 12 tiles of 6 studs, top surface at y 0 (72 x 72)
	  centre     a low sweeper bar (jump it) that keeps teams moving
	  bumpers    four, between the sweeper and the spawn ring
	  edges      open: fall off and you respawn at your spawn spot
	  slime      y -30 (Hazard)

	Team mode only, never a final, needs 4+ contestants.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tags = require(ReplicatedStorage.Shared.Tags)

local Build = require(script.Parent.Parent.Util.Build)
local Obstacles = require(script.Parent.Parent.Util.Obstacles)

local C = Build.Colors

local TILE = 6
local COUNT = 12
local NEUTRAL = { Color3.fromRGB(236, 232, 255), Color3.fromRGB(220, 214, 245) }

local function build(model: Model, origin: Vector3)
	local floor = Instance.new("Folder")
	floor.Name = "PaintFloor"
	local first = -(COUNT - 1) / 2 * TILE
	for row = 1, COUNT do
		for col = 1, COUNT do
			Build.part(floor, {
				Name = string.format("Tile_%d_%d", row, col),
				Size = Vector3.new(TILE, 1.5, TILE),
				Position = origin + Vector3.new(first + (col - 1) * TILE, -0.75, first + (row - 1) * TILE),
				Color = NEUTRAL[(row + col) % 2 + 1],
				Material = Enum.Material.Concrete, -- turns smooth once painted
				Tags = { Tags.PaintTile },
			})
		end
	end
	floor.Parent = model

	Build.spawnRing(model, origin, 28, 24)

	-- Centre sweeper keeps the middle contested.
	Obstacles.sweeper(model, origin + Vector3.new(0, 1.6, 0), 34, 0.9, C.spinner)

	-- Four bumpers between the sweeper's reach (17) and the spawn ring (28).
	for _, offset in { Vector3.new(22, 0, 0), Vector3.new(-22, 0, 0), Vector3.new(0, 0, 22), Vector3.new(0, 0, -22) } do
		Obstacles.bumper(model, origin + offset, 5, 4, 45)
	end

	-- Corner posts and a sign (decoration).
	local reach = COUNT * TILE / 2 + 3
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			Build.box(model, "Post", origin + Vector3.new(sx * reach, -10, sz * reach), Vector3.new(3, 40, 3), C.edge)
			Build.box(model, "PostCap", origin + Vector3.new(sx * reach, 11, sz * reach), Vector3.new(5, 2, 5), C.bounce)
		end
	end
	Build.sign(model, "COLOR CLASH", origin + Vector3.new(0, 16, reach + 4), origin, Vector2.new(30, 6))

	Obstacles.hazardFloor(model, origin + Vector3.new(0, -30, 0), Vector2.new(170, 170))
end

return {
	id = "ColorClash",
	displayName = "Color Clash",
	mode = "Team",
	description = "Paint the floor in your team's colour. The team with the fewest tiles is out!",
	rounds = true,
	final = false,
	minPlayers = 4,
	weight = 0.8,
	timeLimit = 90,
	-- AI contestants: wander the whole floor and keep moving (painting
	-- happens wherever they walk).
	botArea = { x = 0, z = 0, radius = 30, margin = 2 },
	botKeepMoving = true,
	build = build,
}
